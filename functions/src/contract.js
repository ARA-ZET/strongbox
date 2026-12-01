/**
 * The client signs their pickup's storage contract on their own phone — the
 * `signContract` callable.
 *
 * At the door the driver goes through the contract with the client (the
 * items scanned and photographed, their monthly price, the once-off
 * charges and the key terms). The client signs on the driver's phone, or
 * the driver taps "Send to the client's phone" (`contractSentAt`) and the
 * client signs in their own app. That signature comes here: clients can't
 * write jobs (firestore.rules), and a driver mustn't be able to forge it
 * (`clientSignatureKept`). The driver then countersigns and completes the
 * sign-off (JobRepository.signOff), which keeps this signature as it is.
 *
 * onJobUpdated tells the driver the client has signed (src/messages.js).
 */
const { HttpsError } = require("firebase-functions/v2/https");
const { FieldValue } = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

const { COL, AUDIT } = require("./constants");

/** A signature pad export is ~10–40 KB; anything near this isn't one. */
const MAX_PNG_BYTES = 200 * 1024;
const MAX_NAME = 80;
const PNG_MAGIC = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

function bad(message) {
  return new HttpsError("invalid-argument", message);
}

/**
 * The signature PNG from the request's base64, checked. Pure.
 * @param {unknown} base64
 * @return {Buffer}
 * @throws {HttpsError}
 */
function decodeSignature(base64) {
  if (typeof base64 !== "string" || !base64) {
    throw bad("Sign in the box first.");
  }
  // Base64 is 4 characters per 3 bytes: refuse oversize before decoding.
  if (base64.length > Math.ceil(MAX_PNG_BYTES / 3) * 4 + 4) {
    throw bad("That signature is too large.");
  }
  const png = Buffer.from(base64, "base64");
  if (png.length < PNG_MAGIC.length ||
      !png.subarray(0, PNG_MAGIC.length).equals(PNG_MAGIC)) {
    throw bad("That isn't a signature image.");
  }
  if (png.length > MAX_PNG_BYTES) throw bad("That signature is too large.");
  return png;
}

/** The signer's name as it goes on the contract, or null. Pure. */
function signerName(raw) {
  const name = String(raw || "").replace(/\s+/g, " ").trim()
      .slice(0, MAX_NAME);
  return name || null;
}

/**
 * Whether [clientId] may sign [job]'s contract now. Pure.
 * @param {object|undefined} job
 * @param {string} clientId
 * @throws {HttpsError}
 */
function checkSignable(job, clientId) {
  if (!job || job.isDeleted || job.clientId !== clientId ||
      job.type !== "pickup") {
    throw new HttpsError("not-found", "We couldn't find that pickup.");
  }
  if (job.clientSignedAt) {
    throw new HttpsError("failed-precondition",
        "This contract is already signed.");
  }
  if (job.status !== "inProgress" || !job.arrivedAt) {
    throw new HttpsError("failed-precondition",
        "You sign the contract when your driver is with you.");
  }
  if (!job.contractSentAt) {
    throw new HttpsError("failed-precondition",
        "Your driver hasn't sent the contract to your phone — sign on " +
        "theirs, or ask them to send it.");
  }
  const scanned = new Set(job.scannedUnitIds || []);
  const skipped = new Set(job.notCollectedUnitIds || []);
  const expected = (job.storageUnitIds || []).filter((id) => !skipped.has(id));
  if (!expected.length || !expected.every((id) => scanned.has(id))) {
    throw new HttpsError("failed-precondition",
        "Your driver is still scanning your items — sign once they're done.");
  }
  const photographed = new Set(job.photographedUnitIds || []);
  if (![...scanned].every((id) => photographed.has(id))) {
    throw new HttpsError("failed-precondition",
        "Your driver is still photographing your items — sign once " +
        "they're done.");
  }
}

/** Where the client's own-phone signature is kept (purged with the job). */
function clientSignaturePath(tenantId, jobId) {
  return `${tenantId}/jobs/${jobId}/client-signature.png`;
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{upload: function(string, Buffer): Promise<string>}} storage
 *   saves a PNG at a path and returns its download URL
 */
function createContract(db, storage) {
  /** data: { jobId, signaturePng (base64), name? } → { jobId, signed } */
  async function signContract(request) {
    const uid = request.auth && request.auth.uid;
    if (!uid) throw new HttpsError("unauthenticated", "Sign in first.");
    const user = await db.collection(COL.users).doc(uid).get();
    if (!user.exists || user.get("role") !== "client" ||
        !user.get("clientId") || user.get("isDeleted") === true) {
      throw new HttpsError("permission-denied",
          "Contracts are signed from the client's account.");
    }
    const clientId = user.get("clientId");
    const data = request.data || {};
    const jobId = typeof data.jobId === "string" ? data.jobId : "";
    if (!jobId || jobId.includes("/")) throw bad("Choose a pickup to sign.");
    const png = decodeSignature(data.signaturePng);
    const name = signerName(data.name);
    const jobDoc = db.collection(COL.jobs).doc(jobId);

    // Check before uploading, then again in the transaction.
    const first = await jobDoc.get();
    const job = first.exists ? first.data() : undefined;
    checkSignable(job, clientId);
    const url = await storage.upload(
        clientSignaturePath(job.tenantId, jobId), png);

    await db.runTransaction(async (txn) => {
      const snap = await txn.get(jobDoc);
      const fresh = snap.exists ? snap.data() : undefined;
      checkSignable(fresh, clientId);
      const now = FieldValue.serverTimestamp();
      txn.update(jobDoc, {
        clientSignatureUrl: url,
        clientConfirmMethod: "signature",
        clientSignedAt: now,
        clientSignedOn: "clientPhone",
        recipientName: name || fresh.clientName || null,
        updatedAt: now,
      });
      txn.create(db.collection(COL.auditEvents).doc(), {
        tenantId: fresh.tenantId,
        actorId: uid,
        actorRole: "client",
        action: AUDIT.contractSigned,
        entityType: "job",
        entityId: jobId,
        metadata: {
          signedOn: "clientPhone",
          units: (fresh.scannedUnitIds || []).length,
        },
        timestamp: now,
      });
    });

    logger.info("Contract signed on the client's phone", { jobId });
    return { jobId, signed: true };
  }

  return { signContract };
}

module.exports = {
  createContract,
  checkSignable,
  decodeSignature,
  signerName,
  clientSignaturePath,
  MAX_PNG_BYTES,
};
