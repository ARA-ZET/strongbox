/**
 * Online invoice payments through Paystack (docs/23_BILLING.md).
 *
 * `createInvoicePayment` (client callable) opens a Paystack checkout for one
 * open invoice. Paystack then calls `paystackWebhook`, which confirms the
 * charge with Paystack and settles the invoice — the same `paid` state an
 * admin records for an EFT, so onInvoiceUpdated notifies the client and
 * recomputes their billing status as usual.
 *
 * The invoice stays the source of truth: it is charged exactly its amount
 * (we absorb the processing fee), and nothing is settled on the client's
 * say-so — only on a charge Paystack itself confirms. Every confirmed charge
 * is recorded in `payments/{reference}` (admin read), including ones that
 * could not be applied and need a refund.
 */
const crypto = require("node:crypto");
const { FieldValue } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");

const { COL, NOTIFY, AUDIT, SYSTEM_ACTOR, APP_URL } = require("./constants");
const billing = require("./billing");

const PAYSTACK_API = "https://api.paystack.co";
/** Invoice.paidBy for online payments (an admin's uid for EFTs). */
const PAID_BY = "paystack";

/** What happened to a confirmed charge (`payments.outcome`). */
const OUTCOME = {
  applied: "applied",
  // The invoice was already paid or voided — the money must go back.
  alreadySettled: "alreadySettled",
  // Paystack charged a different amount or currency than the invoice.
  mismatch: "mismatch",
  // No such invoice.
  unmatched: "unmatched",
};

/** Rand (invoice amounts) → cents (Paystack amounts). */
function toCents(amountZar) {
  return Math.round(Number(amountZar) * 100);
}

/**
 * A fresh Paystack reference per attempt — Paystack refuses a reused one, and
 * a client may abandon a checkout and try again. Starts with the invoice
 * reference so a payment is recognisable in the Paystack dashboard.
 * @param {string} invoiceReference "INV-20261214-7K3QX9"
 * @param {number} nowMs
 * @param {string} nonce random suffix
 * @return {string} e.g. "INV-20261214-7K3QX9-mb2k9x1a-4f7c"
 */
function paymentReference(invoiceReference, nowMs, nonce) {
  return `${invoiceReference}-${nowMs.toString(36)}-${nonce}`;
}

/**
 * Whether [signature] (the `x-paystack-signature` header) is the HMAC-SHA512
 * of [rawBody] under our secret key — i.e. the request came from Paystack.
 * @param {Buffer|string} rawBody
 * @param {string|undefined} signature
 * @param {string} secretKey
 * @return {boolean}
 */
function validSignature(rawBody, signature, secretKey) {
  if (!rawBody || !signature || !secretKey) return false;
  const expected = crypto.createHmac("sha512", secretKey)
      .update(rawBody).digest();
  let given;
  try {
    given = Buffer.from(String(signature), "hex");
  } catch (_) {
    return false;
  }
  return given.length === expected.length &&
    crypto.timingSafeEqual(given, expected);
}

/** Paystack returns `metadata` as an object, a JSON string, or "". */
function metadataOf(transaction) {
  const raw = transaction && transaction.metadata;
  if (raw && typeof raw === "object") return raw;
  if (typeof raw === "string" && raw.trim().startsWith("{")) {
    try {
      return JSON.parse(raw);
    } catch (_) {
      return {};
    }
  }
  return {};
}

/**
 * Where the client lands after checkout. The app may ask to return to the
 * page it is on (a preview channel, localhost in development), but only on
 * our own origins — never an arbitrary site.
 * @param {unknown} requested
 * @return {string}
 */
function returnUrl(requested) {
  const fallback = `${APP_URL}/client/subscription`;
  if (typeof requested !== "string" || requested.length > 500) return fallback;
  let url;
  try {
    url = new URL(requested);
  } catch (_) {
    return fallback;
  }
  const local = url.protocol === "http:" &&
    (url.hostname === "localhost" || url.hostname === "127.0.0.1");
  const ours = url.protocol === "https:" && (
    url.origin === APP_URL ||
    /^strongbox-app(--[a-z0-9-]+)?\.(web\.app|firebaseapp\.com)$/
        .test(url.hostname));
  return local || ours ? requested : fallback;
}

/**
 * What to do with a charge Paystack has confirmed as successful.
 * @param {object|undefined} invoice the invoice doc, if it exists
 * @param {{amount: number, currency: string}} transaction verified by Paystack
 * @return {string} an OUTCOME
 */
function outcomeFor(invoice, transaction) {
  if (!invoice || invoice.isDeleted) return OUTCOME.unmatched;
  if (String(transaction.currency).toUpperCase() !== "ZAR" ||
      Number(transaction.amount) !== toCents(invoice.amount)) {
    return OUTCOME.mismatch;
  }
  return invoice.status === "open" ? OUTCOME.applied : OUTCOME.alreadySettled;
}

/** "Paid online by card · Paystack INV-…" — shown to admins on the invoice. */
function paymentNote(transaction) {
  const channel = String(transaction.channel || "").replace(/_/g, " ");
  return `Paid online${channel ? ` by ${channel}` : ""} · ` +
    `Paystack ${transaction.reference}`;
}

/** The admin alert for a charge that could not be applied. */
function problemAlert(outcome, transaction, invoice) {
  const paid = billing.formatZar(Number(transaction.amount) / 100);
  const ref = transaction.reference;
  if (outcome === OUTCOME.alreadySettled) {
    return {
      title: "Online payment needs a refund",
      body: `${paid} was paid online for ${invoice.reference}, which was ` +
        `already ${invoice.status}. Refund Paystack payment ${ref}.`,
    };
  }
  if (outcome === OUTCOME.mismatch) {
    return {
      title: "Online payment doesn't match its invoice",
      body: `${paid} was paid online for ${invoice.reference} ` +
        `(${billing.formatZar(invoice.amount)}). The invoice was left open — ` +
        `check Paystack payment ${ref}.`,
    };
  }
  return {
    title: "Online payment with no invoice",
    body: `${paid} was paid online but matches no invoice. ` +
      `Check Paystack payment ${ref}.`,
  };
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{secretKey: () => string, fetch?: typeof fetch}} options
 *   `secretKey` is read per call, so the secret is only needed by the two
 *   functions that declare it.
 */
function createPayments(db, options) {
  const http = options.fetch || fetch;

  /** Calls the Paystack API; resolves to its `data`, or throws. */
  async function paystack(method, path, body) {
    const response = await http(`${PAYSTACK_API}${path}`, {
      method,
      headers: {
        "Authorization": `Bearer ${options.secretKey()}`,
        "Content-Type": "application/json",
      },
      body: body ? JSON.stringify(body) : undefined,
    });
    let json = null;
    try {
      json = await response.json();
    } catch (_) {
      // Not JSON — handled below.
    }
    if (!response.ok || !json || json.status !== true) {
      const error = new Error(
          `Paystack ${method} ${path.split("?")[0]} failed: ` +
          `${response.status} ${(json && json.message) || ""}`.trim());
      error.status = response.status;
      throw error;
    }
    return json.data;
  }

  /**
   * data: { invoiceId, returnUrl? } → { authorizationUrl, reference }
   * Opens a Paystack checkout for the caller's own open invoice.
   */
  async function createInvoicePayment(request) {
    const uid = request.auth && request.auth.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
    const user = await db.collection(COL.users).doc(uid).get();
    if (!user.exists || user.get("role") !== "client" ||
      !user.get("clientId") || user.get("isDeleted") === true) {
      throw new HttpsError("permission-denied",
          "Invoices are paid from a client account.");
    }
    const clientId = user.get("clientId");
    const data = request.data || {};
    const invoiceId = typeof data.invoiceId === "string" ? data.invoiceId : "";
    if (!invoiceId || invoiceId.includes("/")) {
      throw new HttpsError("invalid-argument", "Choose an invoice to pay.");
    }

    const snap = await db.collection(COL.invoices).doc(invoiceId).get();
    const invoice = snap.exists ? snap.data() : undefined;
    // The same answer for "not yours" and "not there".
    if (!invoice || invoice.isDeleted || invoice.clientId !== clientId) {
      throw new HttpsError("not-found", "We couldn't find that invoice.");
    }
    if (invoice.status !== "open") {
      throw new HttpsError("failed-precondition",
          "This invoice is no longer open — there is nothing to pay.");
    }
    const cents = toCents(invoice.amount);
    if (!(cents > 0)) {
      throw new HttpsError("failed-precondition",
          "This invoice has nothing to pay.");
    }
    const email = (request.auth.token && request.auth.token.email) ||
      user.get("email");
    if (!email) {
      throw new HttpsError("failed-precondition",
          "Add an email address to your account before paying online.");
    }

    const reference = paymentReference(invoice.reference, Date.now(),
        crypto.randomBytes(2).toString("hex"));
    let checkout;
    try {
      checkout = await paystack("POST", "/transaction/initialize", {
        email,
        amount: cents,
        currency: "ZAR",
        reference,
        callback_url: returnUrl(data.returnUrl),
        metadata: {
          invoiceId,
          clientId,
          tenantId: invoice.tenantId,
          invoiceReference: invoice.reference,
        },
      });
    } catch (error) {
      logger.error("Paystack checkout failed", { invoiceId, error });
      throw new HttpsError("unavailable",
          "Online payment isn't available right now. Try again in a " +
          "moment, or pay by EFT.");
    }
    logger.info("Paystack checkout opened", { invoiceId, clientId, reference });
    return { authorizationUrl: checkout.authorization_url, reference };
  }

  /**
   * Applies a charge Paystack confirmed as successful: settles its invoice,
   * or records why it could not. Safe to run twice for one reference.
   * @param {object} transaction Paystack's verified transaction
   * @return {Promise<string>} an OUTCOME, or "duplicate"
   */
  async function applyPayment(transaction) {
    const reference = String(transaction.reference || "");
    const meta = metadataOf(transaction);
    const invoiceId = typeof meta.invoiceId === "string" &&
      meta.invoiceId && !meta.invoiceId.includes("/") ? meta.invoiceId : null;
    const paymentRef = db.collection(COL.payments).doc(reference);
    const invoiceRef = invoiceId ?
      db.collection(COL.invoices).doc(invoiceId) : null;
    const now = FieldValue.serverTimestamp();

    return db.runTransaction(async (txn) => {
      // All reads before any write.
      const existing = await txn.get(paymentRef);
      if (existing.exists) return "duplicate";
      const invoiceSnap = invoiceRef ? await txn.get(invoiceRef) : null;
      const invoice = invoiceSnap && invoiceSnap.exists ?
        invoiceSnap.data() : undefined;
      const outcome = outcomeFor(invoice, transaction);
      const tenantId = (invoice && invoice.tenantId) || meta.tenantId || null;

      txn.create(paymentRef, {
        tenantId,
        provider: "paystack",
        reference,
        providerId: transaction.id || null,
        invoiceId: invoice ? invoiceId : null,
        clientId: invoice ? invoice.clientId : null,
        amount: Number(transaction.amount) / 100,
        currency: String(transaction.currency || "").toLowerCase(),
        channel: transaction.channel || null,
        outcome,
        needsRefund: outcome === OUTCOME.alreadySettled,
        paidAt: transaction.paid_at || null,
        isDeleted: false,
        createdAt: now,
      });

      if (outcome === OUTCOME.applied) {
        txn.update(invoiceRef, {
          status: "paid",
          paidAt: now,
          paidBy: PAID_BY,
          paymentNote: paymentNote(transaction),
          updatedAt: now,
        });
        // Same shape as the app's AuditAction.invoicePaid event.
        txn.create(db.collection(COL.auditEvents).doc(), {
          tenantId,
          actorId: SYSTEM_ACTOR,
          actorRole: "admin",
          action: AUDIT.invoicePaid,
          entityType: "client",
          entityId: invoice.clientId,
          metadata: {
            invoiceId,
            reference: invoice.reference,
            amount: invoice.amount,
            provider: "paystack",
            paymentReference: reference,
          },
          timestamp: now,
        });
      } else if (tenantId) {
        const alert = problemAlert(outcome, transaction, invoice);
        txn.create(db.collection(COL.notifications).doc(), {
          tenantId,
          type: NOTIFY.systemAlert,
          priority: "high", // money to check or refund
          title: alert.title,
          body: alert.body,
          userId: null, // all admins
          entityType: invoice ? "client" : null,
          entityId: invoice ? invoice.clientId : null,
          isRead: false,
          isDeleted: false,
          createdAt: now,
        });
      }
      return outcome;
    });
  }

  /**
   * The Paystack webhook. 401 unless Paystack signed it; otherwise 200 once
   * the event is handled (or is one we ignore), 500 to have Paystack retry.
   * @param {import("firebase-functions/v2/https").Request} req
   * @param {import("express").Response} res
   */
  async function handleWebhook(req, res) {
    if (req.method !== "POST") {
      res.status(405).send("Method not allowed");
      return;
    }
    if (!validSignature(req.rawBody, req.get("x-paystack-signature"),
        options.secretKey())) {
      logger.warn("Paystack webhook: bad signature");
      res.status(401).send("Invalid signature");
      return;
    }
    const event = req.body || {};
    const reference = event.data && event.data.reference;
    if (event.event !== "charge.success" || typeof reference !== "string" ||
      !reference || reference.includes("/")) {
      res.status(200).send("Ignored");
      return;
    }

    try {
      // Never trust the event body for the amount — ask Paystack.
      const transaction = await paystack("GET",
          `/transaction/verify/${encodeURIComponent(reference)}`);
      if (transaction.status !== "success") {
        logger.warn("Paystack webhook: charge not successful",
            { reference, status: transaction.status });
        res.status(200).send("Not successful");
        return;
      }
      const outcome = await applyPayment(transaction);
      const log = outcome === OUTCOME.applied || outcome === "duplicate" ?
        logger.info : logger.error;
      log("Paystack payment handled", { reference, outcome });
      res.status(200).send("OK");
    } catch (error) {
      logger.error("Paystack webhook failed", { reference, error });
      res.status(500).send("Try again");
    }
  }

  return { createInvoicePayment, applyPayment, handleWebhook };
}

module.exports = {
  createPayments,
  toCents,
  paymentReference,
  validSignature,
  metadataOf,
  returnUrl,
  outcomeFor,
  paymentNote,
  problemAlert,
  OUTCOME,
  PAID_BY,
};
