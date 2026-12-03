const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const zlib = require("node:zlib");

const {
  COLORS,
  invoicePdf,
  receiptPdf,
  contractPdf,
  priceNoticePdf,
  noticeIntro,
  receiptNumber,
  documentPath,
  storagePathFromUrl,
  formatDayTime,
  sizeText,
} = require("../src/documents");
const TERMS = require("../src/contract-terms.g.json");

/** A 1×1 PNG, standing in for a signature pad export. */
const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0l" +
  "EQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=", "base64");

const BUSINESS = {
  name: "StrongBox Logistics",
  contactPhone: "071 909 0839",
  contactEmail: "hello@strongbox.co.za",
  address: { line1: "1 Dock Rd", city: "Cape Town", postCode: "8001" },
  paymentInstructions: "FNB · Acc 123456789 · Branch 250655",
};
const CLIENT = {
  id: "client-1",
  displayName: "Thandi Nkosi",
  email: "thandi@example.com",
  phone: "071 555 0101",
  address: { line1: "12 Long St", city: "Cape Town" },
};
const INVOICE = {
  id: "client-1_2026-12-01_job-1",
  reference: "INV-20261201-7K3QX9-A2",
  status: "open",
  amount: 1180,
  description: "Storage from 1 Dec 2026 + pickup",
  lines: [
    { unitId: "u1", qrCodeId: "SBX-0001-A1", label: "Kitchen box",
      rateZar: 195, periodStart: new Date("2026-12-01T08:00:00Z") },
    { unitId: "u2", qrCodeId: "SBX-0002-A1", label: "Desk", rateZar: 335,
      periodStart: new Date("2026-12-01T08:00:00Z") },
  ],
  charges: [
    { jobId: "job-1", label: "Collection (bakkie)", amountZar: 325 },
    { jobId: "job-1", label: "Return delivery (bakkie)", amountZar: 325 },
  ],
  createdAt: new Date("2026-12-01T09:40:00Z"),
  dueAt: new Date("2026-12-08T09:40:00Z"),
};
const JOB = {
  type: "pickup",
  status: "collected",
  driverId: "driver-1",
  driverName: "Sipho Dlamini",
  clientName: "Thandi Nkosi",
  recipientName: "Thandi Nkosi",
  address: { line1: "12 Long St", city: "Cape Town" },
  onceOffZar: 650,
  onceOffLines: [
    { label: "Collection (bakkie)", amountZar: 325 },
    { label: "Return delivery (bakkie)", amountZar: 325 },
  ],
  clientSignedAt: new Date("2026-12-01T07:30:00Z"),
  clientSignedOn: "clientPhone",
  driverSignedAt: new Date("2026-12-01T07:34:00Z"),
  driverSignerName: "Sipho Dlamini",
  collectedAt: new Date("2026-12-01T07:34:00Z"),
};
const UNITS = [
  { id: "u1", qrCodeId: "SBX-0001-A1", label: "Kitchen box",
    monthlyRateZar: 195, condition: "good" },
  { id: "u2", qrCodeId: "SBX-0002-A1", label: "Desk", monthlyRateZar: 335,
    dimensionsCm: { length: 120, width: 60, height: 75 },
    condition: "damaged" },
];

/** Every content stream, inflated, joined — enough to find what's drawn. */
function contents(pdf) {
  const raw = pdf.toString("latin1");
  const out = [];
  const re = /stream\r?\n/g;
  let match;
  while ((match = re.exec(raw))) {
    const start = match.index + match[0].length;
    const end = raw.indexOf("endstream", start);
    const bytes = pdf.subarray(start, end);
    try {
      out.push(zlib.inflateSync(bytes).toString("latin1"));
    } catch {
      // not deflated (e.g. image data) — skip
    }
  }
  return out.join("\n");
}

/** Text drawn in [pdf]: each TJ run's hex strings, decoded, one per line. */
function drawnText(pdf) {
  return [...contents(pdf).matchAll(/\[([^\]]*)\] TJ/g)]
      .map((run) => [...run[1].matchAll(/<([0-9a-fA-F]*)>/g)]
          .map((hex) => Buffer.from(hex[1], "hex").toString("latin1"))
          .join(""))
      .join("\n");
}

const isPdf = (buffer) => buffer.subarray(0, 5).toString() === "%PDF-";

test("an invoice PDF carries its reference, lines, total and how to pay",
    async () => {
      const pdf = await invoicePdf(INVOICE, CLIENT, BUSINESS);
      assert.ok(isPdf(pdf));
      const text = drawnText(pdf);
      for (const expected of ["INVOICE", INVOICE.reference, "DUE",
        "Thandi Nkosi", "SBX-0001-A1", "Kitchen box", "R195.00",
        "Collection (bakkie)", "R1,180.00", "Due 8 Dec 2026",
        "FNB · Acc 123456789"]) {
        assert.ok(text.includes(expected), `missing "${expected}"`);
      }
      // Account number, never the Firebase id.
      assert.ok(!text.includes("client-1"));
      assert.match(text, /Account SB-[0-9A-Z]{6}/);
    });

test("a receipt says paid in full, when, how and for which invoice",
    async () => {
      const paid = { ...INVOICE, status: "paid", paidBy: "paystack",
        paidAt: new Date("2026-12-02T10:00:00Z") };
      const pdf = await receiptPdf(paid, CLIENT, BUSINESS);
      assert.ok(isPdf(pdf));
      const text = drawnText(pdf);
      for (const expected of ["RECEIPT", "RCT-20261201-7K3QX9-A2",
        `For invoice ${INVOICE.reference}`, "Paid 2 Dec 2026",
        "Paid in full", "R1,180.00", "Online"]) {
        assert.ok(text.includes(expected), `missing "${expected}"`);
      }
    });

const NOTICE = {
  reference: "PN-20261202-7K3QX9-4F",
  direction: "mixed",
  noticeDays: 30,
  issuedAt: new Date("2026-12-02T08:00:00Z"),
  effectiveFrom: new Date("2026-12-13T22:00:00Z"),
  currentMonthlyZar: 390,
  newMonthlyZar: 370,
  lines: [
    { qrCodeId: "SBX-0001-A1", label: "Kitchen box", oldRateZar: 195,
      newRateZar: 220, effectiveFrom: new Date("2027-01-13T22:00:00Z") },
    { qrCodeId: "SBX-0002-A1", label: "Desk", oldRateZar: 195,
      newRateZar: 150, effectiveFrom: new Date("2026-12-13T22:00:00Z") },
  ],
};

test("a price notice lists each item's price now, new and from when",
    async () => {
      const pdf = await priceNoticePdf(NOTICE, CLIENT, BUSINESS);
      assert.ok(isPdf(pdf));
      const text = drawnText(pdf);
      for (const expected of ["PRICE NOTICE", NOTICE.reference,
        "Thandi Nkosi", "Issued 2 Dec 2026", "First change 14 Dec 2026",
        "SBX-0001-A1", "Kitchen box", "R195.00", "R220.00", "14 Jan 2027",
        "R150.00", "R390.00", "R370.00", "no minimum term",
        "071 909 0839"]) {
        assert.ok(text.includes(expected), `missing "${expected}"`);
      }
      assert.ok(!text.includes("client-1"));
    });

test("a price notice opens with what changes and when", () => {
  assert.match(noticeIntro({ ...NOTICE, direction: "increase" }),
      /first payment at least 30 days from this notice/);
  assert.match(noticeIntro({ ...NOTICE, direction: "decrease" }),
      /lowering .* each item's next payment/);
  assert.match(noticeIntro(NOTICE), /goes up: .* lower price starts/);
  assert.match(noticeIntro({ ...NOTICE, direction: "withdrawn" }),
      /won't happen/);
});

test("receipt numbers follow the invoice reference", () => {
  assert.equal(receiptNumber({ reference: "INV-20261201-7K3QX9" }),
      "RCT-20261201-7K3QX9");
  assert.equal(receiptNumber({ reference: "X-1" }), "RCT-X-1");
  assert.equal(receiptNumber({}), "RCT-PAID");
});

test("the contract has both parties, the items, the terms and both dated " +
    "signatures", async () => {
  const pdf = await contractPdf({ job: JOB, jobId: "job-1", units: UNITS,
    client: CLIENT, business: BUSINESS,
    signatures: { client: PNG, driver: PNG } });
  assert.ok(isPdf(pdf));
  const text = drawnText(pdf);
  for (const expected of ["STORAGE CONTRACT", `Terms version ${TERMS.version}`,
    "Thandi Nkosi", "SBX-0002-A1", "Desk · 120×60×75 cm", "Damaged",
    "R530.00", "Collection (bakkie)", "Key terms", "Insurance",
    "strongbox.co.za/terms", "By signing",
    "Signed 1 Dec 2026, 09:30 SAST", // the client, in SAST
    "On their own phone", "Sipho Dlamini",
    "Signed 1 Dec 2026, 09:34 SAST"]) { // the driver
    assert.ok(text.includes(expected), `missing "${expected}"`);
  }
  assert.match(text, /Order PU-[0-9A-Z]{6}/);
  assert.match(text, /Driver E-ID DRV-[0-9A-Z]{6}/);
  assert.ok(!text.includes("driver-1") && !text.includes("job-1"));
  // Both signature images are drawn.
  assert.equal((contents(pdf).match(/\/I\d+ Do/g) || []).length, 2);
});

test("a contract signed on the driver's phone says so; a missing image " +
    "is marked, not hidden", async () => {
  const pdf = await contractPdf({ job: { ...JOB, clientSignedOn:
    "driverPhone" }, jobId: "job-1", units: UNITS, client: CLIENT,
  business: BUSINESS, signatures: { client: null, driver: PNG } });
  const text = drawnText(pdf);
  assert.ok(text.includes("On the driver's phone"));
  assert.ok(text.includes("Not signed"));
});

test("documents are filed per client; signature URLs map back to paths",
    () => {
      assert.equal(documentPath("t", "c", "contracts", "job-1"),
          "t/documents/c/contracts/job-1.pdf");
      assert.equal(storagePathFromUrl("https://firebasestorage.googleapis" +
        ".com/v0/b/app.appspot.com/o/strongbox-default%2Fjobs%2Fjob-1%2F" +
        "signature.png?alt=media&token=abc"),
      "strongbox-default/jobs/job-1/signature.png");
      assert.equal(storagePathFromUrl("https://storage.test/plain.png"),
          null);
      assert.equal(storagePathFromUrl(null), null);
    });

test("dates read in SAST; sizes in cm", () => {
  assert.equal(formatDayTime(new Date("2026-12-01T22:15:00Z")),
      "2 Dec 2026, 00:15 SAST");
  assert.equal(formatDayTime(null), "");
  assert.equal(sizeText({ dimensionsCm: { length: 1, width: 2,
    height: 3 } }), "1×2×3 cm");
  assert.equal(sizeText({}), "");
});

test("PDF colours match the design tokens", () => {
  const tokens = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "..",
      "packages", "tokens", "tokens.json"), "utf8")).color;
  for (const [name, value] of Object.entries(COLORS)) {
    assert.equal(value.toUpperCase(), String(tokens[name]).toUpperCase(),
        name);
  }
});
