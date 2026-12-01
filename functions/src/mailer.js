/**
 * Outbound email. Everything that emails someone writes a doc to `mail`:
 *
 *   { to, message: { subject, text, html }, replyTo?,
 *     attachments?: [{ filename, storagePath, contentType }], ... }
 *
 * Attachments are files in Storage (the PDFs src/filing.js files), read at
 * send time so the doc stays small.
 *
 * and `onMailCreated` (index.js) sends it over SMTP, then records the
 * outcome on the same doc — the shape the Trigger Email extension uses:
 *
 *   delivery: { state: "SUCCESS" | "ERROR", attempts, error?, messageId?,
 *               startTime, endTime }
 *
 * SMTP works with any provider (Brevo, Resend, SendGrid, Gmail/Workspace,
 * the domain host's mail). The connection is one secret, SMTP_URL, e.g.
 * `smtps://user:password@smtp-relay.brevo.com:465`.
 */
const nodemailer = require("nodemailer");

/** Test hook: `SMTP_URL=json://` builds messages without sending them. */
const JSON_TRANSPORT = "json://";

/**
 * Placeholder secret value meaning "not set up yet" — lets the functions
 * deploy before an SMTP account exists (see docs/EMAIL_SETUP.md).
 */
const NOT_CONFIGURED = "none";

/** A nodemailer transport for [smtpUrl], or null when it isn't set. */
function transportFor(smtpUrl) {
  const url = String(smtpUrl || "").trim();
  if (!url || url.toLowerCase() === NOT_CONFIGURED) return null;
  if (url === JSON_TRANSPORT) return nodemailer.createTransport({ jsonTransport: true });
  return nodemailer.createTransport(url);
}

/** Most attachments one email carries (a document, maybe two). */
const MAX_ATTACHMENTS = 5;

/**
 * The doc's attachments as nodemailer wants them, read from Storage.
 * @param {Array<{filename: string, storagePath: string,
 *   contentType?: string}>|undefined} list
 * @param {function(string): Promise<Buffer>|undefined} download
 * @return {Promise<object[]>}
 */
async function attachmentsFor(list, download) {
  if (!Array.isArray(list) || list.length === 0) return [];
  if (list.length > MAX_ATTACHMENTS) {
    throw new Error(`Too many attachments (${list.length}).`);
  }
  if (!download) throw new Error("Attachments need Storage access.");
  return Promise.all(list.map(async (file) => {
    if (!file || !file.storagePath) throw new Error("Attachment has no file.");
    return {
      filename: file.filename || "document.pdf",
      contentType: file.contentType || "application/pdf",
      content: await download(file.storagePath),
    };
  }));
}

/**
 * Sends one `mail` doc.
 * @param {{to: string, message: {subject: string, text?: string,
 *   html?: string}, replyTo?: string, attachments?: object[]}} mail
 * @param {{transport: object|null, from: string, replyTo?: string,
 *   download?: function(string): Promise<Buffer>}} options — [download]
 *   reads an attachment from Storage
 * @return {Promise<{state: string, error?: string, messageId?: string}>}
 */
async function sendMail(mail, { transport, from, replyTo, download }) {
  if (!transport) {
    return { state: "ERROR", error: "Email sending is not set up (SMTP_URL)." };
  }
  const message = mail.message || {};
  if (!mail.to || !message.subject) {
    return { state: "ERROR", error: "Missing recipient or subject." };
  }
  try {
    const attachments = await attachmentsFor(mail.attachments, download);
    const info = await transport.sendMail({
      from,
      to: mail.to,
      replyTo: mail.replyTo || replyTo || undefined,
      subject: message.subject,
      text: message.text,
      html: message.html,
      ...(attachments.length ? { attachments } : {}),
    });
    if (info.rejected && info.rejected.length > 0) {
      return {
        state: "ERROR",
        error: `Rejected by the mail server: ${info.rejected.join(", ")}`,
      };
    }
    return { state: "SUCCESS", messageId: info.messageId || null };
  } catch (error) {
    // e.g. bad credentials, unknown host, recipient refused, an
    // attachment that can't be read.
    return { state: "ERROR", error: String(error.message || error) };
  }
}

module.exports = { transportFor, sendMail, JSON_TRANSPORT, NOT_CONFIGURED };
