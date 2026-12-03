const test = require("node:test");
const assert = require("node:assert/strict");

const { createFiling, invoiceEmail, receiptEmail, contractEmail,
  priceNoticeEmail, priceNoticeSummary } = require("../src/filing");

const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0l" +
  "EQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=", "base64");
const TENANT = "strongbox-default";
const SIG_URL = (path) => "https://firebasestorage.googleapis.com/v0/b/x/o/" +
  `${encodeURIComponent(path)}?alt=media&token=t`;

const INVOICE = {
  tenantId: TENANT,
  clientId: "client-1",
  reference: "INV-20261201-7K3QX9-A2",
  status: "open",
  amount: 1180,
  description: "Storage from 1 Dec 2026",
  lines: [{ unitId: "u1", qrCodeId: "SBX-0001-A1", label: "Kitchen box",
    rateZar: 195 }],
  charges: [],
  dueAt: new Date("2026-12-08T09:40:00Z"),
};
const JOB = {
  tenantId: TENANT,
  clientId: "client-1",
  type: "pickup",
  status: "collected",
  driverId: "driver-1",
  storageUnitIds: ["u1", "u2", "u3"],
  scannedUnitIds: ["u1", "u2"],
  notCollectedUnitIds: ["u3"],
  clientSignatureUrl: SIG_URL(`${TENANT}/jobs/job-1/client-signature.png`),
  clientSignedAt: new Date("2026-12-01T07:30:00Z"),
  clientSignedOn: "clientPhone",
  driverSignatureUrl: SIG_URL(`${TENANT}/jobs/job-1/driver-signature.png`),
  driverSignedAt: new Date("2026-12-01T07:34:00Z"),
  recipientName: "Thandi Nkosi",
};

/** Firestore + Storage + store stand-ins that record what's written. */
function setup({ prefs, clientExists = true } = {}) {
  const docs = {
    [`clients/client-1`]: clientExists ? {
      tenantId: TENANT, displayName: "Thandi Nkosi",
      email: "thandi@example.com", primaryUserId: "user-1",
    } : undefined,
    [`tenants/${TENANT}`]: { name: "StrongBox Logistics" },
    "users/user-1": { role: "client", email: "thandi@example.com",
      notificationPrefs: prefs || {} },
    "storageUnits/u1": { qrCodeId: "SBX-0001-A1", label: "Kitchen box",
      monthlyRateZar: 195 },
    "storageUnits/u2": { qrCodeId: "SBX-0002-A1", label: "Desk",
      monthlyRateZar: 335 },
  };
  const updates = [];
  const saved = new Map();
  const mail = new Map();
  const notices = new Map();
  const snapshot = (path) => {
    const data = docs[path];
    return { id: path.split("/")[1], exists: data !== undefined,
      data: () => data, get: (f) => data && data[f] };
  };
  const db = {
    collection: (name) => ({
      doc: (id) => ({
        path: `${name}/${id}`,
        get: async () => snapshot(`${name}/${id}`),
        update: async (fields) => updates.push({ path: `${name}/${id}`,
          fields }),
      }),
    }),
    getAll: async (...refs) => refs.map((ref) => snapshot(ref.path)),
  };
  const bucket = {
    save: async (path, bytes, type) => saved.set(path, { bytes, type }),
    download: async (path) => {
      if (path.endsWith("signature.png")) return PNG;
      throw new Error(`No such object: ${path}`);
    },
  };
  const store = {
    createOnce: async (ref, data) => {
      if (mail.has(ref.path)) return false;
      mail.set(ref.path, data);
      return true;
    },
    deliverOnce: async (tenantId, draft, id) => {
      if (notices.has(id)) return false;
      notices.set(id, draft);
      return true;
    },
  };
  return { filing: createFiling(db, bucket, store), updates, saved, mail,
    notices };
}

const isPdf = (buffer) => buffer.subarray(0, 5).toString() === "%PDF-";

test("an issued invoice is filed and emailed with its PDF", async () => {
  const { filing, updates, saved, mail } = setup();
  const path = await filing.fileInvoice("inv-1", INVOICE);

  assert.equal(path, `${TENANT}/documents/client-1/invoices/inv-1.pdf`);
  assert.ok(isPdf(saved.get(path).bytes));
  assert.equal(saved.get(path).type, "application/pdf");
  assert.deepEqual(updates, [{ path: "invoices/inv-1",
    fields: { pdfPath: path } }]);
  const sent = mail.get("mail/invoice-inv-1");
  assert.equal(sent.to, "thandi@example.com");
  assert.match(sent.message.subject, /^Invoice INV-20261201-7K3QX9-A2 — /);
  assert.deepEqual(sent.attachments, [{
    filename: "INV-20261201-7K3QX9-A2.pdf", storagePath: path,
    contentType: "application/pdf" }]);

  // Filed already (a retried trigger, or the update it made): nothing.
  assert.equal(await filing.fileInvoice("inv-1",
      { ...INVOICE, pdfPath: path }), null);
});

test("invoice emails follow the client's setting; the PDF is filed anyway",
    async () => {
      const { filing, saved, mail } = setup({
        prefs: { invoiceReadyEmail: false } });
      await filing.fileInvoice("inv-1", INVOICE);
      assert.equal(saved.size, 1);
      assert.equal(mail.size, 0);
    });

test("a paid invoice gets a numbered receipt, filed and emailed",
    async () => {
      const { filing, updates, saved, mail } = setup();
      const paid = { ...INVOICE, status: "paid", paidBy: "paystack",
        paidAt: new Date("2026-12-02T10:00:00Z") };
      const path = await filing.fileReceipt("inv-1", paid);

      assert.equal(path, `${TENANT}/documents/client-1/receipts/inv-1.pdf`);
      assert.ok(isPdf(saved.get(path).bytes));
      assert.deepEqual(updates[0].fields, { receiptPath: path,
        receiptNumber: "RCT-20261201-7K3QX9-A2" });
      const sent = mail.get("mail/receipt-inv-1");
      assert.equal(sent.message.subject,
          "Payment received — receipt RCT-20261201-7K3QX9-A2");
      assert.equal(sent.attachments[0].filename,
          "RCT-20261201-7K3QX9-A2.pdf");

      // Not paid, or receipted already: nothing.
      assert.equal(await filing.fileReceipt("inv-2", INVOICE), null);
      assert.equal(await filing.fileReceipt("inv-1",
          { ...paid, receiptPath: path }), null);
    });

test("the signed contract is filed, the client told, and always emailed",
    async () => {
      // Even with invoice emails off: the contract is the record.
      const { filing, updates, saved, mail, notices } = setup({
        prefs: { invoiceReadyEmail: false, bookingUpdatesEmail: false } });
      const path = await filing.fileContract("job-1", JOB);

      assert.equal(path, `${TENANT}/documents/client-1/contracts/job-1.pdf`);
      const pdf = saved.get(path).bytes;
      assert.ok(isPdf(pdf));
      assert.deepEqual(updates, [{ path: "jobs/job-1",
        fields: { contractPath: path } }]);

      const notice = notices.get("contract-job-1");
      assert.equal(notice.to, "client");
      assert.equal(notice.type, "contractSigned");
      // Only what was collected: u3 was not there.
      assert.match(notice.body, /^PU-[0-9A-Z]{6}: 2 items, signed by you/);
      assert.equal(notice.emailSeparately, true);

      const sent = mail.get("mail/contract-job-1");
      assert.equal(sent.to, "thandi@example.com");
      assert.match(sent.message.subject,
          /^Your signed storage contract — PU-/);
      assert.match(sent.attachments[0].filename,
          /^StrongBox contract PU-[0-9A-Z]{6}\.pdf$/);
      assert.equal(sent.attachments[0].storagePath, path);
    });

test("a contract whose signature image is missing is still filed",
    async () => {
      const { filing, saved } = setup();
      const path = await filing.fileContract("job-1", { ...JOB,
        driverSignatureUrl: SIG_URL("gone.png") });
      assert.ok(isPdf(saved.get(path).bytes));
    });

test("no contract to file: not a pickup, unsigned, filed, or no client",
    async () => {
      const { filing, saved } = setup();
      assert.equal(await filing.fileContract("j", { ...JOB,
        type: "delivery" }), null);
      assert.equal(await filing.fileContract("j", { ...JOB,
        clientSignedAt: null }), null);
      assert.equal(await filing.fileContract("j", { ...JOB,
        contractPath: "x.pdf" }), null);
      assert.equal(await setup({ clientExists: false }).filing
          .fileContract("j", JOB), null);
      assert.equal(saved.size, 0);
    });

const NOTICE = {
  tenantId: TENANT,
  clientId: "client-1",
  reference: "PN-20261202-7K3QX9-4F",
  direction: "increase",
  noticeDays: 30,
  issuedAt: new Date("2026-12-02T08:00:00Z"),
  effectiveFrom: new Date("2027-01-13T22:00:00Z"),
  currentMonthlyZar: 195,
  newMonthlyZar: 220,
  lines: [{ unitId: "u1", qrCodeId: "SBX-0001-A1", label: "Kitchen box",
    oldRateZar: 195, newRateZar: 220,
    effectiveFrom: new Date("2027-01-13T22:00:00Z"), withdrawn: false }],
  isDeleted: false,
};

test("a price notice is filed, the client told, and always emailed",
    async () => {
      // Even with invoice emails off: it's the formal notice.
      const { filing, updates, saved, mail, notices } = setup({
        prefs: { invoiceReadyEmail: false } });
      const path = await filing.filePriceNotice("n1", NOTICE);

      assert.equal(path, `${TENANT}/documents/client-1/notices/n1.pdf`);
      assert.ok(isPdf(saved.get(path).bytes));
      assert.deepEqual(updates, [{ path: "priceNotices/n1",
        fields: { pdfPath: path } }]);

      const notice = notices.get("price-notice-n1");
      assert.equal(notice.type, "priceChange");
      assert.equal(notice.entityType, "priceNotice");
      assert.equal(notice.title, "Notice of a price change");
      assert.equal(notice.body, "The storage price of 1 item goes up from " +
        "14 Jan 2027. Those items will cost R220.00 a month.");

      const sent = mail.get("mail/price-notice-n1");
      assert.equal(sent.to, "thandi@example.com");
      assert.match(sent.message.subject, /^Notice of a price change — PN-/);
      assert.equal(sent.attachments[0].filename,
          "StrongBox PN-20261202-7K3QX9-4F.pdf");

      // Filed once.
      assert.equal(await filing.filePriceNotice("n1",
          { ...NOTICE, pdfPath: path }), null);
    });

test("price notice wording follows what changes", () => {
  assert.match(priceNoticeSummary({ ...NOTICE, direction: "decrease" }),
      /goes down from 14 Jan 2027/);
  assert.match(priceNoticeSummary({ ...NOTICE, direction: "withdrawn" }),
      /won't happen/);
  assert.match(priceNoticeEmail(NOTICE).text,
      /ask for any item back in the app before its new price starts/);
});

test("the document emails say what's attached and where else to find it",
    () => {
      const invoice = invoiceEmail(INVOICE);
      assert.match(invoice.text, /is attached/);
      assert.match(invoice.text, /due 8 Dec 2026/);
      assert.match(invoice.text, /\/client\/subscription/);
      assert.match(receiptEmail(INVOICE, "RCT-1").text,
          /We received R1,180\.00 for invoice INV-/);
      const contract = contractEmail(JOB, "job-1");
      assert.match(contract.text, /countersigned by your driver/);
      assert.match(contract.text, /\/client\/orders\/job-1/);
      assert.ok(!contract.subject.includes("job-1"));
    });
