#!/usr/bin/env node
/**
 * Issues one open TEST invoice to a client, so online payment (Pay now →
 * Paystack → paystackWebhook) can be tried without doing a whole pickup first.
 *
 *   node scripts/test-invoice.cjs <client email>            # dry run
 *   node scripts/test-invoice.cjs <client email> --yes      # writes it
 *   --amount <rand>      default 50
 *   --project <id>       default strongbox-app
 *
 * The invoice is a real `invoices` doc ("Test invoice", one charge line), so
 * the client sees it under Billing and it counts as owed until it is paid or
 * an admin voids it (client page → Invoices → Void…). Only use it with the
 * Paystack TEST key and a test client. Needs Application Default Credentials
 * (`gcloud auth application-default login`) for an owner of the project.
 */
const path = require("node:path");
module.paths.push(path.join(__dirname, "..", "functions", "node_modules"));

const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } =
  require("firebase-admin/firestore");
const { clientRef } = require("../functions/src/references");
const { INVOICE_DUE_DAYS } = require("../functions/src/constants");

const args = process.argv.slice(2);
const flag = (name, fallback) => {
  const at = args.indexOf(name);
  return at >= 0 ? args[at + 1] : fallback;
};
const email = args.find((arg) => arg.includes("@"));
const execute = args.includes("--yes");
const amount = Number(flag("--amount", "50"));
const projectId = flag("--project", "strongbox-app");

async function main() {
  if (!email || !(amount > 0) || !Number.isFinite(amount)) {
    throw new Error("Usage: node scripts/test-invoice.cjs <client email> " +
      "[--amount <rand>] [--yes]");
  }
  initializeApp({ credential: applicationDefault(), projectId });
  const db = getFirestore();

  const users = await db.collection("users")
      .where("email", "in", [...new Set([email, email.toLowerCase()])]).get();
  const user = users.docs.find((doc) =>
    doc.get("role") === "client" && doc.get("clientId") &&
    doc.get("isDeleted") !== true);
  if (!user) throw new Error(`No client account with the email ${email}.`);
  const clientId = user.get("clientId");
  const tenantId = user.get("tenantId");

  const now = new Date();
  const stamp = now.getTime().toString(36).toUpperCase();
  const id = `${clientId}_test-${stamp}`;
  const invoice = {
    tenantId,
    clientId,
    reference: `INV-TEST${stamp.slice(-4)}-${clientRef(clientId).slice(3)}`,
    description: "Test invoice",
    amount,
    currency: "zar",
    status: "open",
    lines: [],
    charges: [{ jobId: "test", label: "Test charge", amountZar: amount }],
    storageZar: 0,
    unitCount: 0,
    unpricedUnitCount: 0,
    periodStart: Timestamp.fromDate(now),
    periodEnd: Timestamp.fromDate(now),
    dueAt: Timestamp.fromDate(
        new Date(now.getTime() + INVOICE_DUE_DAYS * 24 * 60 * 60 * 1000)),
    isDeleted: false,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };

  console.log(`Project: ${projectId}   Mode: ${execute ? "WRITE" : "dry run"}`);
  console.log(`Client:  ${email}`);
  console.log(`Invoice: ${invoice.reference}  R${amount.toFixed(2)}  (${id})`);
  if (!execute) {
    console.log("\nNothing written. Add --yes to issue it.");
    return;
  }
  await db.collection("invoices").doc(id).create(invoice);
  console.log("\nIssued. Sign in as that client → Billing → Pay now.");
}

main().catch((error) => {
  console.error(error.message || error);
  process.exit(1);
});
