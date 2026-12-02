/**
 * The PDFs a client keeps — invoices, receipts, the signed storage
 * contract and notices of a price change. Pure renderers (data in, PDF bytes out) built with pdfkit and
 * its built-in Helvetica, so no fonts are bundled. index.js files them in
 * Storage under `{tenantId}/documents/{clientId}/…` (documentPath) and
 * attaches them to the client's email; the app opens the filed copy.
 *
 * The invoice mirrors the app's own (app/lib/core/utils/invoice_pdf.dart),
 * which still draws invoices issued before PDFs were filed.
 */
const PDFDocument = require("pdfkit");

const TERMS = require("./contract-terms.g.json");
const { formatZar } = require("./billing");
const { clientRef, jobRef } = require("./references");
const { staffRef } = require("./messages");
const { TIME_ZONE } = require("./constants");

/**
 * Brand colours from packages/tokens/tokens.json (test/documents.test.js
 * fails if they drift).
 */
const COLORS = Object.freeze({
  navyDeep: "#0A1A33",
  accentDeep: "#1557B5",
  textPrimary: "#10203A",
  textSecondary: "#4A5A72",
  border: "#C3D2E6",
  surfaceContainer: "#E3ECF7",
  statusSuccess: "#00783F",
  statusError: "#BA1A1A",
});

const MARGIN = 50;
const PAGE_WIDTH = 595.28; // A4, points
const CONTENT = PAGE_WIDTH - MARGIN * 2;

// ----------------------------------------------------------------- values

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
}

const dayFormat = new Intl.DateTimeFormat("en-GB", {
  timeZone: TIME_ZONE, day: "numeric", month: "short", year: "numeric",
});
const timeFormat = new Intl.DateTimeFormat("en-GB", {
  timeZone: TIME_ZONE, hour: "2-digit", minute: "2-digit", hour12: false,
});

/** "1 Dec 2026" in SAST, or "" for no date. */
function formatDay(value) {
  const date = toDate(value);
  return date ? dayFormat.format(date) : "";
}

/** "1 Dec 2026, 09:30 SAST", or "" for no date. */
function formatDayTime(value) {
  const date = toDate(value);
  return date ?
    `${dayFormat.format(date)}, ${timeFormat.format(date)} SAST` : "";
}

/** "RCT-20261214-7K3QX9" — the receipt for invoice INV-20261214-7K3QX9. */
function receiptNumber(invoice) {
  const reference = String(invoice.reference || "");
  return reference.startsWith("INV-") ?
    `RCT-${reference.slice(4)}` : `RCT-${reference || "PAID"}`;
}

/**
 * Where a client's document is filed — readable by them and staff, written
 * only by functions (storage.rules).
 * @param {string} tenantId
 * @param {string} clientId
 * @param {"invoices"|"receipts"|"contracts"} kind
 * @param {string} id the invoice or job id
 * @return {string}
 */
function documentPath(tenantId, clientId, kind, id) {
  return `${tenantId}/documents/${clientId}/${kind}/${id}.pdf`;
}

/**
 * The Storage path inside a Firebase download URL
 * (`…/v0/b/{bucket}/o/{path}?alt=media&token=…`), or null.
 * @param {string|undefined|null} url
 * @return {string|null}
 */
function storagePathFromUrl(url) {
  if (typeof url !== "string") return null;
  const match = /\/o\/([^?#]+)/.exec(url);
  if (!match) return null;
  try {
    return decodeURIComponent(match[1]);
  } catch {
    return null;
  }
}

/** "120×60×45 cm" for an item priced by its size, else "". */
function sizeText(unit) {
  const cm = unit && unit.dimensionsCm;
  if (!cm || !cm.length || !cm.width || !cm.height) return "";
  return `${cm.length}×${cm.width}×${cm.height} cm`;
}

function addressLines(address) {
  if (!address) return [];
  return [
    address.line1,
    address.line2,
    [address.city, address.postCode].filter(Boolean).join(" "),
  ].filter((line) => line && String(line).trim());
}

// ------------------------------------------------------------- rendering

/**
 * Runs [draw] on a new A4 document and resolves its bytes.
 * @param {{title: string, author: string}} info
 * @param {function(PDFKit.PDFDocument): void} draw
 * @return {Promise<Buffer>}
 */
function render(info, draw) {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({
      size: "A4",
      margin: MARGIN,
      bufferPages: true,
      info: { Title: info.title, Author: info.author },
    });
    const chunks = [];
    doc.on("data", (chunk) => chunks.push(chunk));
    doc.on("end", () => resolve(Buffer.concat(chunks)));
    doc.on("error", reject);
    try {
      draw(doc);
      footers(doc, info.title);
      doc.end();
    } catch (error) {
      reject(error);
    }
  });
}

/** "Storage contract PU-4F8K2M · page 1 of 2" at the foot of every page. */
function footers(doc, title) {
  const range = doc.bufferedPageRange();
  for (let i = range.start; i < range.start + range.count; i++) {
    doc.switchToPage(i);
    // Below the bottom margin: lift it so pdfkit doesn't add a page.
    const bottom = doc.page.margins.bottom;
    doc.page.margins.bottom = 0;
    doc.font("Helvetica").fontSize(8).fillColor(COLORS.textSecondary)
        .text(`${title} · page ${i - range.start + 1} of ${range.count}`,
            MARGIN, doc.page.height - MARGIN / 2 - 4,
            { width: CONTENT, align: "center", lineBreak: false });
    doc.page.margins.bottom = bottom;
  }
}

/** Business on the left; the document's title and reference on the right. */
function header(doc, business, title, lines) {
  const top = doc.y;
  doc.font("Helvetica-Bold").fontSize(18).fillColor(COLORS.navyDeep)
      .text(business.name || "StrongBox Logistics", MARGIN, top,
          { width: CONTENT * 0.55 });
  doc.font("Helvetica").fontSize(9).fillColor(COLORS.textSecondary);
  for (const line of [...addressLines(business.address),
    business.contactPhone, business.contactEmail].filter(Boolean)) {
    doc.text(line, { width: CONTENT * 0.55 });
  }
  const leftBottom = doc.y;

  const right = MARGIN + CONTENT * 0.55;
  const width = CONTENT * 0.45;
  doc.font("Helvetica-Bold").fontSize(20).fillColor(COLORS.accentDeep)
      .text(title, right, top, { width, align: "right" });
  doc.font("Helvetica-Bold").fontSize(10).fillColor(COLORS.textPrimary);
  for (const line of lines.filter(Boolean)) {
    doc.text(line, right, doc.y, { width, align: "right" });
  }
  doc.x = MARGIN;
  doc.y = Math.max(leftBottom, doc.y) + 24;
}

function label(doc, text) {
  doc.font("Helvetica").fontSize(8).fillColor(COLORS.textSecondary)
      .text(text.toUpperCase(), MARGIN, doc.y, { characterSpacing: 0.6 });
  doc.moveDown(0.2);
}

function body(doc, text, options = {}) {
  doc.font(options.bold ? "Helvetica-Bold" : "Helvetica")
      .fontSize(options.size || 10)
      .fillColor(options.color || COLORS.textPrimary)
      .text(text, options.x ?? MARGIN, options.y ?? doc.y,
          { width: options.width ?? CONTENT, align: options.align });
}

/** Starts a new page when fewer than [needed] points are left. */
function ensureSpace(doc, needed) {
  if (doc.y + needed > doc.page.height - MARGIN) doc.addPage();
}

/**
 * A simple table: a tinted header row, then rows with hairlines.
 * @param {Array<{title: string, width: number, align?: string}>} columns
 *   widths are fractions of the content width
 * @param {string[][]} rows
 */
function table(doc, columns, rows) {
  const pad = 5;
  const widths = columns.map((c) => c.width * CONTENT);
  const drawRow = (cells, bold, fill) => {
    doc.font(bold ? "Helvetica-Bold" : "Helvetica").fontSize(9.5);
    const heights = cells.map((cell, i) => doc.heightOfString(String(cell),
        { width: widths[i] - pad * 2 }));
    const height = Math.max(...heights) + pad * 2;
    ensureSpace(doc, height);
    const y = doc.y;
    if (fill) doc.rect(MARGIN, y, CONTENT, height).fill(fill);
    let x = MARGIN;
    cells.forEach((cell, i) => {
      doc.fillColor(COLORS.textPrimary).text(String(cell), x + pad, y + pad,
          { width: widths[i] - pad * 2, align: columns[i].align || "left" });
      x += widths[i];
    });
    doc.moveTo(MARGIN, y + height).lineTo(MARGIN + CONTENT, y + height)
        .lineWidth(0.5).strokeColor(COLORS.border).stroke();
    doc.x = MARGIN;
    doc.y = y + height;
  };
  drawRow(columns.map((c) => c.title), true, COLORS.surfaceContainer);
  for (const row of rows) drawRow(row, false, null);
  doc.moveDown(0.6);
}

/** "Total   R1,180.00", right-aligned. */
function total(doc, text, amount) {
  ensureSpace(doc, 30);
  const y = doc.y;
  doc.font("Helvetica-Bold").fontSize(10).fillColor(COLORS.textPrimary)
      .text(text, MARGIN, y + 2, { width: CONTENT - 110, align: "right" });
  doc.fontSize(14).text(amount, MARGIN + CONTENT - 105, y,
      { width: 105, align: "right" });
  doc.x = MARGIN;
  doc.moveDown(0.4);
}

function partyBlock(doc, heading, lines, x, y, width) {
  doc.font("Helvetica").fontSize(8).fillColor(COLORS.textSecondary)
      .text(heading.toUpperCase(), x, y, { width, characterSpacing: 0.6 });
  doc.moveDown(0.2);
  lines.filter(Boolean).forEach((line, i) => {
    doc.font(i === 0 ? "Helvetica-Bold" : "Helvetica").fontSize(10)
        .fillColor(COLORS.textPrimary).text(line, x, doc.y, { width });
  });
  return doc.y;
}

function billedTo(doc, client, dates) {
  const y = doc.y;
  const left = partyBlock(doc, "Billed to", [
    client.displayName || client.name || "Client",
    `Account ${clientRef(client.id)}`,
    ...addressLines(client.address),
    client.email,
  ], MARGIN, y, CONTENT * 0.6);
  let right = y;
  doc.y = y;
  for (const [i, line] of dates.filter(Boolean).entries()) {
    doc.font(i === dates.length - 1 ? "Helvetica-Bold" : "Helvetica")
        .fontSize(10).fillColor(COLORS.textPrimary)
        .text(line, MARGIN + CONTENT * 0.6, i === 0 ? y : doc.y,
            { width: CONTENT * 0.4, align: "right" });
    right = doc.y;
  }
  doc.x = MARGIN;
  doc.y = Math.max(left, right) + 18;
}

// ---------------------------------------------------------------- invoice

const INVOICE_STATUS = {
  paid: "PAID", voided: "VOID", uncollectible: "UNCOLLECTIBLE", open: "DUE",
};

function invoiceBody(doc, invoice) {
  body(doc, invoice.description || "Storage", { bold: true });
  doc.moveDown(0.3);
  const lines = invoice.lines || [];
  if (lines.length) {
    table(doc, [
      { title: "UNIT", width: 0.24 },
      { title: "DESCRIPTION", width: 0.46 },
      { title: "PERIOD", width: 0.15 },
      { title: "PER MONTH", width: 0.15, align: "right" },
    ], lines.map((line) => [
      line.qrCodeId || "",
      line.label || "Box",
      formatDay(line.periodStart),
      formatZar(Number(line.rateZar) || 0),
    ]));
  }
  const charges = invoice.charges || [];
  if (charges.length) {
    body(doc, "Once-off charges", { bold: true });
    doc.moveDown(0.3);
    table(doc, [
      { title: "CHARGE", width: 0.8 },
      { title: "AMOUNT", width: 0.2, align: "right" },
    ], charges.map((c) => [c.label || "Charge",
      formatZar(Number(c.amountZar) || 0)]));
  }
}

/**
 * An invoice as the client receives it.
 * @param {object} invoice the invoices/{id} doc (+ `id`)
 * @param {object} client the clients/{id} doc (+ `id`)
 * @param {object} business tenants/{tenantId} (BusinessSettings)
 * @return {Promise<Buffer>}
 */
function invoicePdf(invoice, client, business) {
  return render({ title: invoice.reference || "Invoice",
    author: business.name || "StrongBox Logistics" }, (doc) => {
    header(doc, business, "INVOICE", [invoice.reference,
      INVOICE_STATUS[invoice.status] || "DUE"]);
    billedTo(doc, client, [
      invoice.createdAt && `Issued ${formatDay(invoice.createdAt)}`,
      invoice.dueAt && `Due ${formatDay(invoice.dueAt)}`,
    ]);
    invoiceBody(doc, invoice);
    total(doc, "Total", formatZar(Number(invoice.amount) || 0));
    body(doc, "Prices include 15% VAT.",
        { size: 8, color: COLORS.textSecondary, align: "right" });
    doc.moveDown(1.5);
    if (invoice.status === "open") {
      ensureSpace(doc, 80);
      label(doc, "How to pay");
      body(doc, "Pay online from Billing in the StrongBox app, or by EFT " +
        `quoting reference ${invoice.reference}.`, { bold: true });
      if (business.paymentInstructions) {
        doc.moveDown(0.3);
        body(doc, business.paymentInstructions);
      }
    }
    if (invoice.status === "voided" && invoice.voidReason) {
      body(doc, `Voided: ${invoice.voidReason}`,
          { color: COLORS.textSecondary });
    }
  });
}

/** How it was paid, in words. */
function paymentMethod(invoice) {
  if (invoice.paidBy === "paystack") {
    return invoice.paymentNote ?
      `Online — ${invoice.paymentNote}` : "Online (card / instant EFT)";
  }
  return invoice.paymentNote ? `EFT — ${invoice.paymentNote}` : "EFT";
}

/**
 * The receipt for a paid invoice.
 * @return {Promise<Buffer>}
 */
function receiptPdf(invoice, client, business) {
  const number = invoice.receiptNumber || receiptNumber(invoice);
  return render({ title: number,
    author: business.name || "StrongBox Logistics" }, (doc) => {
    header(doc, business, "RECEIPT", [number,
      `For invoice ${invoice.reference}`]);
    billedTo(doc, client, [
      `Paid ${formatDay(invoice.paidAt)}`,
    ]);
    label(doc, "Payment");
    body(doc, paymentMethod(invoice));
    doc.moveDown(1);
    invoiceBody(doc, invoice);
    total(doc, "Paid in full", formatZar(Number(invoice.amount) || 0));
    doc.moveDown(0.6);
    body(doc, "Thank you. This receipt confirms payment of the invoice " +
      "above; keep it for your records.",
    { size: 9, color: COLORS.statusSuccess, bold: true });
  });
}

// --------------------------------------------------------------- contract

/** One signature: who, the image, when and where it was given. */
function signatureBlock(doc, x, y, width, sig) {
  doc.font("Helvetica").fontSize(8).fillColor(COLORS.textSecondary)
      .text(sig.heading.toUpperCase(), x, y,
          { width, characterSpacing: 0.6 });
  const boxTop = doc.y + 4;
  const boxHeight = 70;
  doc.rect(x, boxTop, width, boxHeight).lineWidth(0.5)
      .strokeColor(COLORS.border).stroke();
  if (sig.png) {
    try {
      doc.image(sig.png, x + 6, boxTop + 4,
          { fit: [width - 12, boxHeight - 8], align: "center",
            valign: "center" });
    } catch {
      doc.font("Helvetica").fontSize(9).fillColor(COLORS.statusError)
          .text("Signature image unavailable", x + 6, boxTop + 28,
              { width: width - 12, align: "center" });
    }
  } else {
    doc.font("Helvetica").fontSize(9).fillColor(COLORS.statusError)
        .text("Not signed", x + 6, boxTop + 28,
            { width: width - 12, align: "center" });
  }
  doc.y = boxTop + boxHeight + 6;
  for (const [i, line] of sig.lines.filter(Boolean).entries()) {
    doc.font(i === 0 ? "Helvetica-Bold" : "Helvetica").fontSize(9.5)
        .fillColor(COLORS.textPrimary).text(line, x, doc.y, { width });
  }
  return doc.y;
}

/**
 * The storage contract a pickup was signed for: the parties, what was
 * collected and its monthly price, the once-off charges, the key terms (and
 * their version), and both signatures with when they were given.
 * @param {object} input
 * @param {object} input.job the jobs/{id} doc
 * @param {string} input.jobId
 * @param {object[]} input.units the units signed for (scanned), with `id`
 * @param {object} input.client clients/{id} (+ `id`)
 * @param {object} input.business tenants/{tenantId}
 * @param {{client: Buffer|null, driver: Buffer|null}} input.signatures
 * @param {object} [input.terms] contract-terms.g.json
 * @return {Promise<Buffer>}
 */
function contractPdf({ job, jobId, units, client, business, signatures,
  terms = TERMS }) {
  const ref = jobRef(jobId, job.type || "pickup");
  const clientName = job.recipientName || client.displayName ||
    job.clientName || "Client";
  return render({ title: `${terms.title} ${ref}`,
    author: business.name || "StrongBox Logistics" }, (doc) => {
    header(doc, business, terms.title.toUpperCase(), [
      `Order ${ref}`,
      `Terms version ${terms.version}`,
    ]);

    // The parties.
    const y = doc.y;
    const half = CONTENT / 2 - 10;
    const left = partyBlock(doc, "Storage provider", [
      business.name || "StrongBox Logistics",
      ...addressLines(business.address),
      business.contactPhone,
      business.contactEmail,
    ], MARGIN, y, half);
    const right = partyBlock(doc, "Client", [
      client.displayName || clientName,
      `Account ${clientRef(client.id)}`,
      ...addressLines(client.address),
      client.phone,
      client.email,
    ], MARGIN + half + 20, y, half);
    doc.x = MARGIN;
    doc.y = Math.max(left, right) + 16;

    label(doc, "Collection");
    const collectedOn = job.collectedAt || job.driverSignedAt ||
      job.clientSignedAt;
    body(doc, [
      formatDay(collectedOn),
      addressLines(job.address).join(", "),
      job.driverId ? `Driver E-ID ${staffRef(job.driverId)}` : "",
    ].filter(Boolean).join(" · "));
    doc.moveDown(0.8);

    // What is stored and what it costs.
    const monthly = units.reduce((sum, unit) =>
      sum + (Number(unit.monthlyRateZar) || 0), 0);
    body(doc, `Items to store (${units.length})`, { bold: true });
    doc.moveDown(0.3);
    table(doc, [
      { title: "CODE", width: 0.22 },
      { title: "ITEM", width: 0.43 },
      { title: "CONDITION", width: 0.17 },
      { title: "PER MONTH", width: 0.18, align: "right" },
    ], units.map((unit) => [
      unit.qrCodeId || "",
      [unit.label || "Box", sizeText(unit)].filter(Boolean).join(" · "),
      unit.condition === "damaged" ? "Damaged" :
        unit.condition ? "Good" : "",
      formatZar(Number(unit.monthlyRateZar) || 0),
    ]));
    total(doc, "Storage, every month", formatZar(monthly));
    const lines = job.onceOffLines || [];
    if (lines.length || job.onceOffZar > 0) {
      doc.moveDown(0.4);
      body(doc, "Once-off charges (on the first invoice)", { bold: true });
      doc.moveDown(0.3);
      table(doc, [
        { title: "CHARGE", width: 0.8 },
        { title: "AMOUNT", width: 0.2, align: "right" },
      ], lines.length ?
        lines.map((l) => [l.label || "Charge",
          formatZar(Number(l.amountZar) || 0)]) :
        [["Pickup and extras", formatZar(Number(job.onceOffZar) || 0)]]);
    }

    // The terms.
    ensureSpace(doc, 120);
    doc.moveDown(0.6);
    body(doc, "Key terms", { bold: true, size: 11 });
    doc.moveDown(0.3);
    for (const term of terms.terms) {
      ensureSpace(doc, 40);
      doc.font("Helvetica-Bold").fontSize(9.5).fillColor(COLORS.textPrimary)
          .text(`${term.heading}. `, MARGIN, doc.y,
              { width: CONTENT, continued: true });
      doc.font("Helvetica").text(term.body);
      doc.moveDown(0.4);
    }
    body(doc, `Full Terms of Service: ${terms.termsUrl} ` +
      `(version ${terms.version}).`, { size: 9, color: COLORS.textSecondary });
    doc.moveDown(0.8);
    // What the signatures accept stays on the page with them.
    const textHeight = doc.font("Helvetica").fontSize(9.5)
        .heightOfString(terms.acceptance, { width: CONTENT - 20 });
    ensureSpace(doc, textHeight + 28 + 175);
    const boxY = doc.y;
    doc.rect(MARGIN, boxY, CONTENT, textHeight + 16)
        .fill(COLORS.surfaceContainer);
    body(doc, terms.acceptance,
        { size: 9.5, x: MARGIN + 10, y: boxY + 8, width: CONTENT - 20 });
    doc.y = boxY + textHeight + 28;

    // Both signatures, with when and where.
    ensureSpace(doc, 170);
    const sigY = doc.y;
    const onTheirPhone = job.clientSignedOn === "clientPhone";
    const a = signatureBlock(doc, MARGIN, sigY, half, {
      heading: "Client",
      png: signatures.client,
      lines: [
        clientName,
        `Signed ${formatDayTime(job.clientSignedAt)}`,
        onTheirPhone ? "On their own phone, in the StrongBox app" :
          "On the driver's phone, at collection",
      ],
    });
    const b = signatureBlock(doc, MARGIN + half + 20, sigY, half, {
      heading: `For ${business.name || "StrongBox Logistics"}`,
      png: signatures.driver,
      lines: [
        job.driverSignerName || job.driverName || "Driver",
        job.driverId ? `Driver E-ID ${staffRef(job.driverId)}` : "",
        `Signed ${formatDayTime(job.driverSignedAt)}`,
      ],
    });
    doc.x = MARGIN;
    doc.y = Math.max(a, b) + 10;
  });
}

// ----------------------------------------------------------- price notice

/** The opening paragraph of a price notice, by its direction. */
function noticeIntro(notice) {
  const days = notice.noticeDays || 30;
  const up = "Your new price starts on each item's first payment at least " +
    `${days} days from this notice, on the date shown. Until then you pay ` +
    "what you pay now.";
  const down = "A lower price starts at the item's next payment, on the " +
    "date shown.";
  switch (notice.direction) {
    case "increase":
      return "We're changing the monthly storage price of the items " +
        `below. ${up}`;
    case "decrease":
      return "We're lowering the monthly storage price of the items below. " +
        down.replace("the item's", "each item's");
    case "mixed":
      return "We're changing the monthly storage price of the items below. " +
        `Where it goes up: ${up.charAt(0).toLowerCase()}${up.slice(1)} ` +
        down;
    default:
      return "A price change we told you about earlier won't happen. The " +
        "items below stay at the price you pay now.";
  }
}

/**
 * A formal notice that the storage price of items a client has stored is
 * changing (src/repricing.js).
 * @param {object} notice the priceNotices/{id} doc
 * @param {object} client the clients/{id} doc (+ `id`)
 * @param {object} business tenants/{tenantId} (BusinessSettings)
 * @return {Promise<Buffer>}
 */
function priceNoticePdf(notice, client, business) {
  const lines = notice.lines || [];
  const withdrawn = lines.filter((line) => line.withdrawn);
  return render({ title: notice.reference || "Price notice",
    author: business.name || "StrongBox Logistics" }, (doc) => {
    header(doc, business, "PRICE NOTICE", [notice.reference]);
    billedTo(doc, client, [
      `Issued ${formatDay(notice.issuedAt)}`,
      notice.effectiveFrom &&
        `First change ${formatDay(notice.effectiveFrom)}`,
    ]);
    body(doc, noticeIntro(notice));
    doc.moveDown(0.8);
    table(doc, [
      { title: "ITEM", width: 0.2 },
      { title: "DESCRIPTION", width: 0.32 },
      { title: "NOW", width: 0.14, align: "right" },
      { title: "NEW", width: 0.14, align: "right" },
      { title: "FROM", width: 0.2, align: "right" },
    ], lines.map((line) => [
      line.qrCodeId || "",
      line.label || "Item",
      formatZar(Number(line.oldRateZar) || 0),
      line.withdrawn ? "No change" : formatZar(Number(line.newRateZar) || 0),
      line.withdrawn ? "—" : formatDay(line.effectiveFrom),
    ]));
    total(doc, "Per month now",
        formatZar(Number(notice.currentMonthlyZar) || 0));
    total(doc, "Per month once the new prices apply",
        formatZar(Number(notice.newMonthlyZar) || 0));
    body(doc, "Monthly prices include 15% VAT.",
        { size: 8, color: COLORS.textSecondary, align: "right" });
    doc.moveDown(1.5);
    if (withdrawn.length && withdrawn.length < lines.length) {
      body(doc, "Items marked \"No change\" had a price change we told " +
        "you about earlier. It won't happen: they stay at the price you " +
        "pay now.", { size: 9 });
      doc.moveDown(1);
    }
    ensureSpace(doc, 90);
    label(doc, "Your options");
    body(doc, "You don't need to do anything. There is no minimum term: if " +
      "you'd rather not pay a new price, ask for the item back in the " +
      "StrongBox app before that price starts. The return trip was paid " +
      "for when we collected it.");
    const contact = [business.contactPhone, business.contactEmail]
        .filter(Boolean).join(" or ");
    if (contact) {
      doc.moveDown(0.6);
      body(doc, `Questions? Contact us on ${contact}.`);
    }
  });
}

module.exports = {
  COLORS,
  invoicePdf,
  priceNoticePdf,
  noticeIntro,
  receiptPdf,
  contractPdf,
  receiptNumber,
  documentPath,
  storagePathFromUrl,
  formatDay,
  formatDayTime,
  sizeText,
};
