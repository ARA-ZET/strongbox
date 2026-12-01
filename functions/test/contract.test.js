const test = require("node:test");
const assert = require("node:assert/strict");
const {
  createContract,
  checkSignable,
  decodeSignature,
  signerName,
  clientSignaturePath,
  MAX_PNG_BYTES,
} = require("../src/contract");

const PNG = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.alloc(64, 1),
]);

/** A pickup at the door, every box scanned and photographed, contract sent. */
const atDoor = (fields) => ({
  tenantId: "strongbox-default",
  clientId: "client-1",
  clientName: "Thandi Mokoena",
  type: "pickup",
  status: "inProgress",
  arrivedAt: new Date("2026-12-01T09:00:00Z"),
  contractSentAt: new Date("2026-12-01T09:20:00Z"),
  storageUnitIds: ["u1", "u2", "u3"],
  scannedUnitIds: ["u1", "u2"],
  notCollectedUnitIds: ["u3"],
  photographedUnitIds: ["u1", "u2"],
  isDeleted: false,
  ...fields,
});

const refuses = (job, code, pattern) => assert.throws(
    () => checkSignable(job, "client-1"),
    (error) => error.code === code && pattern.test(error.message));

test("the client signs once every collected box is scanned and photographed",
    () => {
      assert.doesNotThrow(() => checkSignable(atDoor(), "client-1"));
      refuses(atDoor({ scannedUnitIds: ["u1"] }), "failed-precondition",
          /still scanning/);
      refuses(atDoor({ photographedUnitIds: ["u1"] }), "failed-precondition",
          /still photographing/);
      // Everything marked not collected: nothing to sign for.
      refuses(atDoor({ scannedUnitIds: [], photographedUnitIds: [],
        notCollectedUnitIds: ["u1", "u2", "u3"] }), "failed-precondition",
      /still scanning/);
    });

test("only at the door, after the driver sends it, and only once", () => {
  refuses(atDoor({ arrivedAt: null }), "failed-precondition",
      /driver is with you/);
  refuses(atDoor({ status: "assigned" }), "failed-precondition",
      /driver is with you/);
  refuses(atDoor({ status: "collected" }), "failed-precondition",
      /driver is with you/);
  refuses(atDoor({ contractSentAt: null }), "failed-precondition",
      /hasn't sent the contract/);
  refuses(atDoor({ clientSignedAt: new Date() }), "failed-precondition",
      /already signed/);
});

test("only the client's own pickup", () => {
  refuses(undefined, "not-found", /couldn't find/);
  refuses(atDoor({ clientId: "client-2" }), "not-found", /couldn't find/);
  refuses(atDoor({ isDeleted: true }), "not-found", /couldn't find/);
  refuses(atDoor({ type: "delivery" }), "not-found", /couldn't find/);
});

test("the signature must be a PNG of a sensible size", () => {
  assert.deepEqual(decodeSignature(PNG.toString("base64")), PNG);
  const rejects = (value, pattern) => assert.throws(() =>
    decodeSignature(value), (error) => error.code === "invalid-argument" &&
      pattern.test(error.message));
  rejects(undefined, /Sign in the box/);
  rejects("", /Sign in the box/);
  rejects(Buffer.from("GIF89a-not-a-png").toString("base64"),
      /isn't a signature/);
  const huge = Buffer.concat([PNG, Buffer.alloc(MAX_PNG_BYTES)]);
  rejects(huge.toString("base64"), /too large/);
});

test("the signer's name is tidied and capped", () => {
  assert.equal(signerName("  Thandi   Mokoena "), "Thandi Mokoena");
  assert.equal(signerName(""), null);
  assert.equal(signerName(undefined), null);
  assert.equal(signerName("x".repeat(200)).length, 80);
});

// ------------------------------------------------------------ callable
// An in-memory stand-in for Firestore: doc get, and a transaction with
// get / update / create.

function fakeDb(docs) {
  const writes = [];
  let auto = 0;
  const ref = (name, id) => ({
    path: `${name}/${id}`,
    get: async () => snapshot(docs[`${name}/${id}`]),
  });
  const snapshot = (data) => ({
    exists: data !== undefined,
    data: () => data,
    get: (field) => (data ? data[field] : undefined),
  });
  return {
    writes,
    collection: (name) => ({
      doc: (id) => ref(name, id || `auto-${++auto}`),
    }),
    runTransaction: async (fn) => fn({
      get: async (doc) => snapshot(docs[doc.path]),
      update: (doc, fields) => writes.push({ op: "update", path: doc.path,
        fields }),
      create: (doc, fields) => writes.push({ op: "create", path: doc.path,
        fields }),
    }),
  };
}

function setup(docs) {
  const db = fakeDb(docs);
  const uploads = [];
  const contract = createContract(db, {
    upload: async (path, bytes) => {
      uploads.push({ path, bytes });
      return `https://storage.example/${path}?token=t`;
    },
  });
  return { db, uploads, contract };
}

const CLIENT_USER = { role: "client", clientId: "client-1", isDeleted: false };
const request = (data, uid = "user-1") => ({
  auth: uid ? { uid } : undefined,
  data,
});
const signing = (fields = {}, uid = "user-1") => request({
  jobId: "job-1",
  signaturePng: PNG.toString("base64"),
  name: " Thandi M ",
  ...fields,
}, uid);

test("signing stores the PNG and records who signed, on which phone",
    async () => {
      const { db, uploads, contract } = setup({
        "users/user-1": CLIENT_USER,
        "jobs/job-1": atDoor(),
      });

      const result = await contract.signContract(signing());

      assert.deepEqual(result, { jobId: "job-1", signed: true });
      assert.equal(uploads.length, 1);
      assert.equal(uploads[0].path,
          "strongbox-default/jobs/job-1/client-signature.png");
      assert.equal(uploads[0].path,
          clientSignaturePath("strongbox-default", "job-1"));
      assert.deepEqual(uploads[0].bytes, PNG);

      const update = db.writes.find((w) => w.op === "update");
      assert.equal(update.path, "jobs/job-1");
      assert.equal(update.fields.clientSignatureUrl,
          "https://storage.example/strongbox-default/jobs/job-1/" +
          "client-signature.png?token=t");
      assert.equal(update.fields.clientSignedOn, "clientPhone");
      assert.equal(update.fields.clientConfirmMethod, "signature");
      assert.equal(update.fields.recipientName, "Thandi M");
      assert.ok(update.fields.clientSignedAt, "signed time is set");
      // Status is the driver's to move, after they countersign.
      assert.equal(update.fields.status, undefined);

      const audit = db.writes.find((w) => w.op === "create");
      assert.match(audit.path, /^auditEvents\//);
      assert.equal(audit.fields.action, "contractSigned");
      assert.equal(audit.fields.actorId, "user-1");
      assert.equal(audit.fields.actorRole, "client");
      assert.equal(audit.fields.metadata.signedOn, "clientPhone");
    });

test("no name given: the client's name goes on the contract", async () => {
  const { db, contract } = setup({
    "users/user-1": CLIENT_USER,
    "jobs/job-1": atDoor(),
  });
  await contract.signContract(signing({ name: "" }));
  assert.equal(db.writes[0].fields.recipientName, "Thandi Mokoena");
});

test("only the pickup's client can sign it, and nothing is stored if they " +
    "can't", async () => {
  const rejects = (promise, code) => assert.rejects(promise,
      (error) => error.code === code);

  let { uploads, contract } = setup({ "jobs/job-1": atDoor() });
  await rejects(contract.signContract(signing({}, null)), "unauthenticated");
  await rejects(contract.signContract(signing()), "permission-denied");

  ({ uploads, contract } = setup({
    "users/user-1": { ...CLIENT_USER, role: "driver" },
    "jobs/job-1": atDoor(),
  }));
  await rejects(contract.signContract(signing()), "permission-denied");

  ({ uploads, contract } = setup({
    "users/user-1": { ...CLIENT_USER, clientId: "client-2" },
    "jobs/job-1": atDoor(),
  }));
  await rejects(contract.signContract(signing()), "not-found");

  ({ uploads, contract } = setup({
    "users/user-1": CLIENT_USER,
    "jobs/job-1": atDoor({ contractSentAt: null }),
  }));
  await rejects(contract.signContract(signing()), "failed-precondition");
  await rejects(contract.signContract(signing({ jobId: "a/b" })),
      "invalid-argument");
  await rejects(contract.signContract(signing({ signaturePng: "" })),
      "invalid-argument");
  assert.equal(uploads.length, 0);
});
