/**
 * Filing a client's documents: each invoice when it's issued, a receipt
 * when it's paid, the storage contract when a pickup is signed for, and a
 * notice when the price of items they have stored changes.
 * Each is rendered (src/documents.js), saved to Storage under
 * `{tenantId}/documents/{clientId}/…`, recorded on its doc (`pdfPath`,
 * `receiptPath` + `receiptNumber`, the job's `contractPath`) for the app to
 * open, and emailed with the PDF attached (a `mail` doc with
 * `attachments`, sent by onMailCreated — src/mailer.js).
 *
 * Each step is idempotent: a filed document (its path already set) is not
 * filed again, and the mail ids are fixed (`invoice-{id}`, `receipt-{id}`,
 * `contract-{jobId}`), so a retried trigger never sends twice.
 *
 * Invoice and receipt emails follow the client's "Invoices" email setting;
 * the contract and price notices are always emailed — the record of what
 * was agreed, and the formal notice the terms promise.
 */
const { FieldValue } = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

const { COL, NOTIFY, APP_URL } = require("./constants");
const documents = require("./documents");
const messages = require("./messages");
const { formatZar } = require("./billing");

const PDF = "application/pdf";

// ------------------------------------------------------------ the emails

/** The email an issued invoice goes out with. Pure. */
function invoiceEmail(invoice) {
  const due = documents.formatDay(invoice.dueAt);
  return messages.renderEmail({
    heading: `Invoice ${invoice.reference} — ` +
      `${formatZar(Number(invoice.amount) || 0)}`,
    paragraphs: [
      `Your invoice for ${invoice.description || "storage"} is attached.`,
      (due ? `It's due ${due}. ` : "") + "Pay online from Billing in the " +
        `StrongBox app, or by EFT quoting ${invoice.reference}.`,
    ],
    cta: "Pay or view in the app",
    url: `${APP_URL}/client/subscription`,
  });
}

/** The email a receipt goes out with. Pure. */
function receiptEmail(invoice, number) {
  return messages.renderEmail({
    heading: `Payment received — receipt ${number}`,
    paragraphs: [
      `Thank you. We received ${formatZar(Number(invoice.amount) || 0)} ` +
        `for invoice ${invoice.reference}.`,
      "Your receipt is attached. Your invoices and receipts are also on the " +
        "Billing page in the app.",
    ],
    cta: "View billing",
    url: `${APP_URL}/client/subscription`,
  });
}

/** The email the signed contract goes out with. Pure. */
function contractEmail(job, jobId) {
  const ref = messages.jobReference(job, jobId);
  return messages.renderEmail({
    heading: `Your signed storage contract — ${ref}`,
    paragraphs: [
      "Attached is the storage contract signed at collection by you and " +
        "countersigned by your driver, with the date and time of each " +
        "signature.",
      "It lists every item we're storing for you and its monthly price, " +
        "the once-off charges and the key terms. Keep it for your " +
        "records — it's also on the order in the app.",
    ],
    cta: "View the order",
    url: `${APP_URL}/client/orders/${jobId}`,
  });
}

/** The email a price notice goes out with. Pure. */
function priceNoticeEmail(notice) {
  return messages.renderEmail({
    heading: `Notice of a price change — ${notice.reference}`,
    paragraphs: [
      priceNoticeSummary(notice),
      "The attached notice lists each item, its price now, its new price " +
        "and the date it starts. There is no minimum term: you can ask for " +
        "any item back in the app before its new price starts.",
    ],
    cta: "View in the app",
    url: `${APP_URL}/client/subscription`,
  });
}

/** One sentence on what a price notice changes, for the inbox. Pure. */
function priceNoticeSummary(notice) {
  const count = (notice.lines || []).filter((l) => !l.withdrawn).length;
  const items = `${count} ${count === 1 ? "item" : "items"}`;
  const from = documents.formatDay(notice.effectiveFrom);
  const total = formatZar(Number(notice.newMonthlyZar) || 0);
  switch (notice.direction) {
    case "increase":
      return `The storage price of ${items} goes up from ${from}. ` +
        `Those items will cost ${total} a month.`;
    case "decrease":
      return `The storage price of ${items} goes down from ${from}. ` +
        `Those items will cost ${total} a month.`;
    case "mixed":
      return `The storage price of ${items} changes from ${from}. ` +
        `Those items will cost ${total} a month.`;
    default:
      return "A price change we told you about earlier won't happen. " +
        "Your prices stay as they are.";
  }
}

const attachment = (filename, storagePath) =>
  [{ filename, storagePath, contentType: PDF }];

// ------------------------------------------------------------- Firestore

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{save: function(string, Buffer, string): Promise<void>,
 *   download: function(string): Promise<Buffer>}} bucket
 * @param {ReturnType<import("./store").createStore>} store
 */
function createFiling(db, bucket, store) {
  const { createOnce, deliverOnce } = store;

  /** The client (with `id`), their login's user doc, and the business. */
  async function parties(tenantId, clientId) {
    const [clientSnap, tenantSnap] = await Promise.all([
      db.collection(COL.clients).doc(clientId).get(),
      db.collection(COL.tenants).doc(tenantId).get(),
    ]);
    if (!clientSnap.exists) return null;
    const client = { id: clientSnap.id, ...clientSnap.data() };
    const business = {
      name: "StrongBox Logistics",
      ...(tenantSnap.exists ? tenantSnap.data() : {}),
    };
    let user = null;
    if (client.primaryUserId && !client.isDeleted) {
      const userSnap = await db.collection(COL.users)
          .doc(client.primaryUserId).get();
      user = userSnap.exists ? userSnap.data() : null;
    }
    return { client, business, user };
  }

  async function queueMail(id, to, message, attachments, tenantId) {
    if (!to) return;
    await createOnce(db.collection(COL.mail).doc(id), {
      to,
      message,
      attachments,
      tenantId,
      createdAt: FieldValue.serverTimestamp(),
    });
  }

  /**
   * Files an issued invoice's PDF and emails it.
   * @return {Promise<string|null>} where it was filed, or null (nothing to do)
   */
  async function fileInvoice(invoiceId, invoice) {
    if (!invoice || invoice.isDeleted || invoice.pdfPath) return null;
    const found = await parties(invoice.tenantId, invoice.clientId);
    if (!found) return null;
    const { client, business, user } = found;
    const pdf = await documents.invoicePdf({ ...invoice, id: invoiceId },
        client, business);
    const path = documents.documentPath(invoice.tenantId, client.id,
        "invoices", invoiceId);
    await bucket.save(path, pdf, PDF);
    await db.collection(COL.invoices).doc(invoiceId).update({ pdfPath: path });
    if (messages.wantsEmail(user, NOTIFY.invoiceReady)) {
      await queueMail(`invoice-${invoiceId}`, user.email,
          invoiceEmail(invoice),
          attachment(`${invoice.reference || "invoice"}.pdf`, path),
          invoice.tenantId);
    }
    return path;
  }

  /**
   * Files a paid invoice's receipt and emails it.
   * @return {Promise<string|null>}
   */
  async function fileReceipt(invoiceId, invoice) {
    if (!invoice || invoice.status !== "paid" || invoice.receiptPath) {
      return null;
    }
    const found = await parties(invoice.tenantId, invoice.clientId);
    if (!found) return null;
    const { client, business, user } = found;
    const number = invoice.receiptNumber || documents.receiptNumber(invoice);
    const pdf = await documents.receiptPdf(
        { ...invoice, id: invoiceId, receiptNumber: number }, client,
        business);
    const path = documents.documentPath(invoice.tenantId, client.id,
        "receipts", invoiceId);
    await bucket.save(path, pdf, PDF);
    await db.collection(COL.invoices).doc(invoiceId).update({
      receiptPath: path,
      receiptNumber: number,
    });
    if (messages.wantsEmail(user, NOTIFY.invoicePaid)) {
      await queueMail(`receipt-${invoiceId}`, user.email,
          receiptEmail(invoice, number), attachment(`${number}.pdf`, path),
          invoice.tenantId);
    }
    return path;
  }

  /** A signature image, or null (logged) when it can't be read. */
  async function signature(url, jobId, who) {
    const path = documents.storagePathFromUrl(url);
    if (!path) return null;
    try {
      return await bucket.download(path);
    } catch (error) {
      logger.error("Contract signature unreadable", { jobId, who,
        error: String(error) });
      return null;
    }
  }

  /**
   * Files the storage contract a pickup was signed for, tells the client
   * and emails it.
   * @return {Promise<string|null>}
   */
  async function fileContract(jobId, job) {
    if (!job || job.type !== "pickup" || job.contractPath) return null;
    if (!job.clientSignedAt) return null;
    const found = await parties(job.tenantId, job.clientId);
    if (!found) return null;
    const { client, business, user } = found;

    const skipped = new Set(job.notCollectedUnitIds || []);
    const ids = (job.scannedUnitIds || []).filter((id) => !skipped.has(id));
    const snaps = ids.length ? await db.getAll(...ids.map((id) =>
      db.collection(COL.storageUnits).doc(id))) : [];
    const units = snaps.filter((snap) => snap.exists)
        .map((snap) => ({ id: snap.id, ...snap.data() }))
        .sort((a, b) => String(a.qrCodeId || "")
            .localeCompare(String(b.qrCodeId || "")));
    const [clientPng, driverPng] = await Promise.all([
      signature(job.clientSignatureUrl, jobId, "client"),
      signature(job.driverSignatureUrl, jobId, "driver"),
    ]);

    const pdf = await documents.contractPdf({ job, jobId, units, client,
      business, signatures: { client: clientPng, driver: driverPng } });
    const path = documents.documentPath(job.tenantId, client.id,
        "contracts", jobId);
    await bucket.save(path, pdf, PDF);
    await db.collection(COL.jobs).doc(jobId).update({ contractPath: path });

    const ref = messages.jobReference(job, jobId);
    await deliverOnce(job.tenantId, {
      to: "client",
      type: NOTIFY.contractSigned,
      title: "Your signed storage contract",
      body: `${ref}: ${units.length} ` +
        `${units.length === 1 ? "item" : "items"}, signed by you and ` +
        "countersigned by your driver. A copy is on the order and in " +
        "your email.",
      entityType: "job",
      entityId: jobId,
      emailSeparately: true,
    }, `contract-${jobId}`, job.clientId);
    // Always sent: the record of what was agreed.
    await queueMail(`contract-${jobId}`, (user && user.email) || client.email,
        contractEmail(job, jobId),
        attachment(`StrongBox contract ${ref}.pdf`, path), job.tenantId);
    return path;
  }

  /**
   * Files a price notice, tells the client and emails it — always: it is
   * the written notice the terms promise.
   * @return {Promise<string|null>}
   */
  async function filePriceNotice(noticeId, notice) {
    if (!notice || notice.isDeleted || notice.pdfPath) return null;
    const found = await parties(notice.tenantId, notice.clientId);
    if (!found) return null;
    const { client, business, user } = found;
    const pdf = await documents.priceNoticePdf(notice, client, business);
    const path = documents.documentPath(notice.tenantId, client.id,
        "notices", noticeId);
    await bucket.save(path, pdf, PDF);
    await db.collection(COL.priceNotices).doc(noticeId)
        .update({ pdfPath: path });

    await deliverOnce(notice.tenantId, {
      to: "client",
      type: NOTIFY.priceChange,
      title: notice.direction === "withdrawn" ?
        "A price change is cancelled" : "Notice of a price change",
      body: priceNoticeSummary(notice),
      entityType: "priceNotice",
      entityId: noticeId,
      emailSeparately: true,
    }, `price-notice-${noticeId}`, notice.clientId);
    await queueMail(`price-notice-${noticeId}`,
        (user && user.email) || client.email, priceNoticeEmail(notice),
        attachment(`StrongBox ${notice.reference}.pdf`, path),
        notice.tenantId);
    return path;
  }

  return { fileInvoice, fileReceipt, fileContract, filePriceNotice };
}

module.exports = { createFiling, invoiceEmail, receiptEmail, contractEmail,
  priceNoticeEmail, priceNoticeSummary };
