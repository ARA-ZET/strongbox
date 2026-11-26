/**
 * Applying confirmed Paystack charges against the Firestore emulator
 * (src/payments.js). Paystack's API is stubbed.
 *
 *   npm run test:emulator
 */
const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { createPayments } = require("../src/payments");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";
const SECRET = "sk_test_emulator";
const INVOICE_ID = "client-1_2026-12";
const REFERENCE = "INV-202612-7K3QX9-abc-12ef";

const db = getFirestore(initializeApp({ projectId: PROJECT }, "payments"));

/** What Paystack's verify endpoint answers, per reference. */
let verified = {};
const payments = createPayments(db, {
  secretKey: () => SECRET,
  fetch: async (url) => {
    const data = verified[decodeURIComponent(url.split("/").pop())];
    return { ok: !!data, status: data ? 200 : 404,
      json: async () => (data ? { status: true, data } : { status: false }) };
  },
});

const charge = (fields) => ({
  id: 4099260516,
  reference: REFERENCE,
  amount: 118000,
  currency: "ZAR",
  channel: "card",
  status: "success",
  paid_at: "2026-12-01T08:00:00.000Z",
  metadata: { invoiceId: INVOICE_ID, clientId: "client-1", tenantId: TENANT },
  ...fields,
});

async function clear() {
  for (const name of ["invoices", "payments", "notifications",
    "auditEvents"]) {
    const snap = await db.collection(name).get();
    await Promise.all(snap.docs.map((d) => d.ref.delete()));
  }
  verified = {};
}

const seedInvoice = (fields) => db.doc(`invoices/${INVOICE_ID}`).set({
  tenantId: TENANT, clientId: "client-1", reference: "INV-202612-7K3QX9",
  description: "Storage — December 2026", amount: 1180, currency: "zar",
  status: "open", isDeleted: false, ...fields,
});

/** Docs written by the payment itself — other triggers write here too. */
const count = async (name) => {
  const docs = (await db.collection(name).get()).docs;
  if (name === "auditEvents") {
    return docs.filter((d) => d.get("action") === "invoicePaid").length;
  }
  if (name === "notifications") {
    return docs.filter((d) => d.get("type") === "systemAlert").length;
  }
  return docs.length;
};

test.beforeEach(clear);

test("a confirmed charge settles its invoice, once", async () => {
  await seedInvoice();

  assert.equal(await payments.applyPayment(charge()), "applied");

  const invoice = await db.doc(`invoices/${INVOICE_ID}`).get();
  assert.equal(invoice.get("status"), "paid");
  assert.equal(invoice.get("paidBy"), "paystack");
  assert.ok(invoice.get("paidAt"));
  assert.equal(invoice.get("paymentNote"),
      `Paid online by card · Paystack ${REFERENCE}`);
  assert.equal(invoice.get("amount"), 1180);

  const payment = await db.doc(`payments/${REFERENCE}`).get();
  assert.equal(payment.get("outcome"), "applied");
  assert.equal(payment.get("amount"), 1180);
  assert.equal(payment.get("invoiceId"), INVOICE_ID);
  assert.equal(payment.get("clientId"), "client-1");
  assert.equal(payment.get("tenantId"), TENANT);
  assert.equal(payment.get("needsRefund"), false);

  const audit = (await db.collection("auditEvents").get()).docs
      .filter((d) => d.get("action") === "invoicePaid");
  assert.equal(audit.length, 1);
  assert.equal(audit[0].get("entityId"), "client-1");
  assert.equal(audit[0].get("metadata").paymentReference, REFERENCE);
  assert.equal(await count("notifications"), 0);

  // Paystack retries webhooks: the same charge again changes nothing.
  assert.equal(await payments.applyPayment(charge()), "duplicate");
  assert.equal(await count("auditEvents"), 1);
  assert.equal(await count("payments"), 1);
});

test("two webhooks for one charge at once settle it only once", async () => {
  await seedInvoice();
  const outcomes = await Promise.all(
      [charge(), charge(), charge()].map((c) => payments.applyPayment(c)));
  assert.deepEqual(outcomes.sort(), ["applied", "duplicate", "duplicate"]);
  assert.equal(await count("auditEvents"), 1);
});

test("a second payment for a paid invoice is flagged for a refund",
    async () => {
      await seedInvoice();
      await payments.applyPayment(charge());
      const second = charge({ reference: `${REFERENCE}-2`, id: 2 });

      assert.equal(await payments.applyPayment(second), "alreadySettled");

      const payment = await db.doc(`payments/${REFERENCE}-2`).get();
      assert.equal(payment.get("needsRefund"), true);
      const alerts = (await db.collection("notifications").get()).docs
          .filter((d) => d.get("type") === "systemAlert");
      assert.equal(alerts.length, 1);
      assert.equal(alerts[0].get("userId"), null);
      assert.match(alerts[0].get("body"), /Refund Paystack payment/);
      assert.equal(await count("auditEvents"), 1);
    });

test("a payment for a voided invoice is flagged and the invoice stays voided",
    async () => {
      await seedInvoice({ status: "voided", voidReason: "Billed in error" });
      assert.equal(await payments.applyPayment(charge()), "alreadySettled");
      assert.equal((await db.doc(`invoices/${INVOICE_ID}`).get())
          .get("status"), "voided");
      assert.equal(await count("notifications"), 1);
    });

test("a charge for the wrong amount leaves the invoice open", async () => {
  await seedInvoice();
  assert.equal(await payments.applyPayment(charge({ amount: 100 })),
      "mismatch");
  assert.equal((await db.doc(`invoices/${INVOICE_ID}`).get()).get("status"),
      "open");
  assert.equal((await db.doc(`payments/${REFERENCE}`).get()).get("outcome"),
      "mismatch");
  assert.equal(await count("notifications"), 1);
  assert.equal(await count("auditEvents"), 0);
});

test("a charge with no invoice is recorded and admins are told", async () => {
  assert.equal(await payments.applyPayment(charge()), "unmatched");
  const payment = await db.doc(`payments/${REFERENCE}`).get();
  assert.equal(payment.get("invoiceId"), null);
  assert.equal(await count("notifications"), 1);
});

test("the webhook settles an invoice from a signed event", async () => {
  await seedInvoice();
  verified[REFERENCE] = charge();
  // The event body claims a different amount; only Paystack's record counts.
  const body = { event: "charge.success",
    data: { reference: REFERENCE, amount: 1 } };
  const rawBody = Buffer.from(JSON.stringify(body));
  const signature = crypto.createHmac("sha512", SECRET)
      .update(rawBody).digest("hex");
  const res = { status(code) {
    this.code = code;
    return this;
  }, send() {} };

  await payments.handleWebhook({ method: "POST", rawBody, body,
    get: () => signature }, res);

  assert.equal(res.code, 200);
  assert.equal((await db.doc(`invoices/${INVOICE_ID}`).get()).get("status"),
      "paid");
});
