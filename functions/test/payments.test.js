const test = require("node:test");
const assert = require("node:assert/strict");
const crypto = require("node:crypto");
const {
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
} = require("../src/payments");

const SECRET = "sk_test_unit";
const sign = (body, key = SECRET) =>
  crypto.createHmac("sha512", key).update(body).digest("hex");

const invoice = (fields) => ({
  tenantId: "strongbox-default",
  clientId: "client-1",
  reference: "INV-202612-7K3QX9",
  amount: 1180,
  status: "open",
  isDeleted: false,
  ...fields,
});
const charge = (fields) => ({
  reference: "INV-202612-7K3QX9-abc-12ef",
  amount: 118000,
  currency: "ZAR",
  channel: "card",
  status: "success",
  ...fields,
});

test("rand amounts become whole cents", () => {
  assert.equal(toCents(1180), 118000);
  assert.equal(toCents(295.5), 29550);
  assert.equal(toCents(19.99), 1999); // 1998.9999… in floating point
});

test("each attempt gets its own reference under the invoice's", () => {
  const a = paymentReference("INV-202612-7K3QX9", 1796083200000, "4f7c");
  const b = paymentReference("INV-202612-7K3QX9", 1796083200001, "4f7c");
  assert.match(a, /^INV-202612-7K3QX9-[a-z0-9]+-4f7c$/);
  assert.notEqual(a, b);
});

test("only Paystack's signature over the exact body is accepted", () => {
  const body = Buffer.from(JSON.stringify({ event: "charge.success" }));
  assert.equal(validSignature(body, sign(body), SECRET), true);
  assert.equal(validSignature(body, sign(body, "other-key"), SECRET), false);
  assert.equal(validSignature(Buffer.from("{}"), sign(body), SECRET), false);
  assert.equal(validSignature(body, undefined, SECRET), false);
  assert.equal(validSignature(body, "not-hex", SECRET), false);
  assert.equal(validSignature(body, sign(body), ""), false);
  assert.equal(validSignature(undefined, sign(body), SECRET), false);
});

test("metadata is read whether Paystack sends an object or a string", () => {
  assert.deepEqual(metadataOf({ metadata: { invoiceId: "a_2026-12" } }),
      { invoiceId: "a_2026-12" });
  assert.deepEqual(metadataOf({ metadata: "{\"invoiceId\":\"a_2026-12\"}" }),
      { invoiceId: "a_2026-12" });
  assert.deepEqual(metadataOf({ metadata: "" }), {});
  assert.deepEqual(metadataOf({ metadata: "{broken" }), {});
  assert.deepEqual(metadataOf({}), {});
});

test("checkout only ever returns to our own app", () => {
  const home = "https://app.strongbox.co.za/client/subscription";
  assert.equal(returnUrl(undefined), home);
  assert.equal(returnUrl("https://app.strongbox.co.za/#/client/subscription"),
      "https://app.strongbox.co.za/#/client/subscription");
  assert.equal(returnUrl("http://localhost:5000/client/subscription"),
      "http://localhost:5000/client/subscription");
  assert.equal(returnUrl("https://strongbox-app--pr12-abc.web.app/x"),
      "https://strongbox-app--pr12-abc.web.app/x");
  assert.equal(returnUrl("https://evil.example/app.strongbox.co.za"), home);
  assert.equal(returnUrl("https://app.strongbox.co.za.evil.example/"), home);
  assert.equal(returnUrl("http://app.strongbox.co.za/"), home);
  assert.equal(returnUrl("javascript:alert(1)"), home);
  assert.equal(returnUrl("not a url"), home);
});

test("a matching charge settles an open invoice", () => {
  assert.equal(outcomeFor(invoice(), charge()), OUTCOME.applied);
});

test("a charge is never applied to the wrong amount or currency", () => {
  assert.equal(outcomeFor(invoice(), charge({ amount: 100 })),
      OUTCOME.mismatch);
  assert.equal(outcomeFor(invoice(), charge({ amount: 118001 })),
      OUTCOME.mismatch);
  assert.equal(outcomeFor(invoice(), charge({ currency: "USD" })),
      OUTCOME.mismatch);
});

test("a charge for a settled or missing invoice is flagged, not applied",
    () => {
      assert.equal(outcomeFor(invoice({ status: "paid" }), charge()),
          OUTCOME.alreadySettled);
      assert.equal(outcomeFor(invoice({ status: "voided" }), charge()),
          OUTCOME.alreadySettled);
      assert.equal(outcomeFor(undefined, charge()), OUTCOME.unmatched);
      assert.equal(outcomeFor(invoice({ isDeleted: true }), charge()),
          OUTCOME.unmatched);
    });

test("the invoice note says how it was paid", () => {
  assert.equal(paymentNote(charge()),
      "Paid online by card · Paystack INV-202612-7K3QX9-abc-12ef");
  assert.equal(paymentNote(charge({ channel: "bank_transfer" })),
      "Paid online by bank transfer · Paystack INV-202612-7K3QX9-abc-12ef");
  assert.equal(paymentNote(charge({ channel: undefined })),
      "Paid online · Paystack INV-202612-7K3QX9-abc-12ef");
});

test("admins are told what to do with a charge that wasn't applied", () => {
  const refund = problemAlert(OUTCOME.alreadySettled, charge(),
      invoice({ status: "voided" }));
  assert.match(refund.title, /refund/);
  assert.match(refund.body, /R1,180\.00 .* INV-202612-7K3QX9.* already voided/);
  const wrong = problemAlert(OUTCOME.mismatch, charge({ amount: 100 }),
      invoice());
  assert.match(wrong.body, /R1\.00 .*\(R1,180\.00\).*left open/);
  assert.match(problemAlert(OUTCOME.unmatched, charge(), undefined).body,
      /matches no invoice/);
});

// ------------------------------------------------- callable + webhook
// A read-only stand-in for Firestore: just `collection().doc().get()`.

function fakeDb(docs) {
  return {
    collection: (name) => ({
      doc: (id) => ({
        get: async () => {
          const data = docs[`${name}/${id}`];
          return {
            exists: data !== undefined,
            data: () => data,
            get: (field) => (data ? data[field] : undefined),
          };
        },
      }),
    }),
  };
}

const CLIENT_USER = { role: "client", clientId: "client-1",
  email: "thandi@example.com", isDeleted: false };
const INVOICE_ID = "client-1_2026-12";

function setup(docs, respond) {
  const calls = [];
  const payments = createPayments(fakeDb(docs), {
    secretKey: () => SECRET,
    fetch: async (url, init) => {
      calls.push({ url, init });
      const { status = 200, json } = respond(url, init);
      return { ok: status < 300, status, json: async () => json };
    },
  });
  return { payments, calls };
}

const request = (data, uid = "user-1") => ({
  auth: uid ? { uid, token: { email: "thandi@example.com" } } : undefined,
  data,
});
const rejects = (promise, code) => assert.rejects(promise,
    (error) => error.code === code);

test("paying an open invoice opens a Paystack checkout for its amount",
    async () => {
      const { payments, calls } = setup({
        "users/user-1": CLIENT_USER,
        [`invoices/${INVOICE_ID}`]: invoice(),
      }, () => ({ json: { status: true,
        data: { authorization_url: "https://checkout.paystack.com/abc" } } }));

      const result = await payments.createInvoicePayment(
          request({ invoiceId: INVOICE_ID }));

      assert.equal(result.authorizationUrl,
          "https://checkout.paystack.com/abc");
      assert.equal(calls.length, 1);
      assert.equal(calls[0].url,
          "https://api.paystack.co/transaction/initialize");
      assert.equal(calls[0].init.headers.Authorization, `Bearer ${SECRET}`);
      const sent = JSON.parse(calls[0].init.body);
      assert.equal(sent.amount, 118000);
      assert.equal(sent.currency, "ZAR");
      assert.equal(sent.email, "thandi@example.com");
      assert.equal(sent.reference, result.reference);
      assert.match(sent.reference, /^INV-202612-7K3QX9-/);
      assert.equal(sent.metadata.invoiceId, INVOICE_ID);
      assert.equal(sent.callback_url,
          "https://app.strongbox.co.za/client/subscription");
    });

test("nobody can open a checkout for an invoice that isn't theirs to pay",
    async () => {
      const docs = {
        "users/user-1": CLIENT_USER,
        "users/admin-1": { role: "admin", isDeleted: false },
        "users/gone-1": { ...CLIENT_USER, isDeleted: true },
        [`invoices/${INVOICE_ID}`]: invoice(),
        "invoices/client-2_2026-12": invoice({ clientId: "client-2" }),
        "invoices/paid": invoice({ status: "paid" }),
        "invoices/voided": invoice({ status: "voided" }),
        "invoices/deleted": invoice({ isDeleted: true }),
        "invoices/zero": invoice({ amount: 0 }),
      };
      const { payments, calls } = setup(docs, () => {
        throw new Error("Paystack must not be called");
      });
      const pay = (invoiceId, uid) =>
        payments.createInvoicePayment(request({ invoiceId }, uid));

      await rejects(pay(INVOICE_ID, null), "unauthenticated");
      await rejects(pay(INVOICE_ID, "admin-1"), "permission-denied");
      await rejects(pay(INVOICE_ID, "gone-1"), "permission-denied");
      await rejects(pay(INVOICE_ID, "nobody"), "permission-denied");
      await rejects(pay(""), "invalid-argument");
      await rejects(pay("a/b"), "invalid-argument");
      await rejects(pay("client-2_2026-12"), "not-found");
      await rejects(pay("missing"), "not-found");
      await rejects(pay("deleted"), "not-found");
      await rejects(pay("paid"), "failed-precondition");
      await rejects(pay("voided"), "failed-precondition");
      await rejects(pay("zero"), "failed-precondition");
      assert.equal(calls.length, 0);
    });

test("a Paystack outage is reported without leaking details", async () => {
  const { payments } = setup({
    "users/user-1": CLIENT_USER,
    [`invoices/${INVOICE_ID}`]: invoice(),
  }, () => ({ status: 401, json: { status: false, message: "Invalid key" } }));
  await assert.rejects(
      payments.createInvoicePayment(request({ invoiceId: INVOICE_ID })),
      (error) => error.code === "unavailable" &&
        !/Invalid key|sk_test/.test(error.message));
});

function webhook(body, { signature, method = "POST" } = {}) {
  const rawBody = Buffer.from(JSON.stringify(body));
  const req = {
    method,
    rawBody,
    body,
    get: (name) => name === "x-paystack-signature" ?
      (signature === undefined ? sign(rawBody) : signature) : undefined,
  };
  const res = {
    code: null,
    status(code) {
      this.code = code;
      return this;
    },
    send() {},
  };
  return { req, res };
}

test("the webhook rejects anything Paystack didn't sign", async () => {
  const { payments, calls } = setup({}, () => {
    throw new Error("Paystack must not be called");
  });
  const event = { event: "charge.success", data: { reference: "x" } };

  const forged = webhook(event, { signature: sign("{}") });
  await payments.handleWebhook(forged.req, forged.res);
  assert.equal(forged.res.code, 401);

  const unsigned = webhook(event, { signature: "" });
  await payments.handleWebhook(unsigned.req, unsigned.res);
  assert.equal(unsigned.res.code, 401);

  const get = webhook(event, { method: "GET" });
  await payments.handleWebhook(get.req, get.res);
  assert.equal(get.res.code, 405);
  assert.equal(calls.length, 0);
});

test("the webhook ignores other events and unsuccessful charges",
    async () => {
      const { payments, calls } = setup({}, () => ({ json: { status: true,
        data: { status: "abandoned", reference: "ref-1" } } }));

      const other = webhook({ event: "transfer.success",
        data: { reference: "ref-1" } });
      await payments.handleWebhook(other.req, other.res);
      assert.equal(other.res.code, 200);
      assert.equal(calls.length, 0);

      // Signed "charge.success", but Paystack's own record says otherwise.
      const abandoned = webhook({ event: "charge.success",
        data: { reference: "ref-1" } });
      await payments.handleWebhook(abandoned.req, abandoned.res);
      assert.equal(abandoned.res.code, 200);
      assert.equal(calls[0].url,
          "https://api.paystack.co/transaction/verify/ref-1");
    });

test("the webhook asks Paystack to retry when verifying fails", async () => {
  const { payments } = setup({}, () => ({ status: 503, json: null }));
  const { req, res } = webhook({ event: "charge.success",
    data: { reference: "ref-1" } });
  await payments.handleWebhook(req, res);
  assert.equal(res.code, 500);
});
