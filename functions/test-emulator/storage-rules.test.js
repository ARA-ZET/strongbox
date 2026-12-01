/**
 * storage.rules against the Storage + Firestore emulators: who may read
 * and write the filed documents (invoices, receipts, signed contracts) and
 * the job files around them.
 *
 *   npm run test:emulator     (from functions/)
 */
const test = require("node:test");
const { readFileSync } = require("node:fs");
const { resolve } = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const { doc, setDoc } = require("firebase/firestore");
const { ref, uploadBytes, getBytes } = require("firebase/storage");

const PROJECT = process.env.GCLOUD_PROJECT || "demo-strongbox";
const TENANT = "strongbox-default";
const PDF = new Uint8Array([0x25, 0x50, 0x44, 0x46, 0x2d]); // %PDF-

const USERS = {
  admin: { tenantId: TENANT, role: "admin", isDeleted: false },
  driver: { tenantId: TENANT, role: "driver", isDeleted: false },
  client: { tenantId: TENANT, role: "client", clientId: "client-1",
    isDeleted: false },
  other: { tenantId: TENANT, role: "client", clientId: "client-2",
    isDeleted: false },
};

const INVOICE = `${TENANT}/documents/client-1/invoices/inv-1.pdf`;
const CONTRACT = `${TENANT}/documents/client-1/contracts/job-1.pdf`;

let env;

test.before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT,
    firestore: {
      rules: readFileSync(resolve(__dirname, "../../firestore.rules"), "utf8"),
    },
    storage: {
      rules: readFileSync(resolve(__dirname, "../../storage.rules"), "utf8"),
    },
  });
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const [uid, user] of Object.entries(USERS)) {
      await setDoc(doc(ctx.firestore(), "users", uid), user);
    }
    // What filing.js writes (functions bypass the rules).
    for (const path of [INVOICE, CONTRACT]) {
      await uploadBytes(ref(ctx.storage(), path), PDF,
          { contentType: "application/pdf" });
    }
  });
});
test.after(() => env && env.cleanup());

const storageAs = (uid) => env.authenticatedContext(uid).storage();

test("a client reads their own invoices and contract, not another's",
    async () => {
      await assertSucceeds(getBytes(ref(storageAs("client"), INVOICE)));
      await assertSucceeds(getBytes(ref(storageAs("client"), CONTRACT)));
      await assertFails(getBytes(ref(storageAs("other"), INVOICE)));
      await assertFails(getBytes(ref(storageAs("other"), CONTRACT)));
      await assertFails(getBytes(ref(env.unauthenticatedContext().storage(),
          INVOICE)));
    });

test("admins read filed documents; drivers don't", async () => {
  await assertSucceeds(getBytes(ref(storageAs("admin"), INVOICE)));
  await assertFails(getBytes(ref(storageAs("driver"), CONTRACT)));
});

test("no app writes a filed document — not staff, not the client",
    async () => {
      for (const uid of ["admin", "driver", "client"]) {
        await assertFails(uploadBytes(ref(storageAs(uid), CONTRACT), PDF,
            { contentType: "application/pdf" }));
        await assertFails(uploadBytes(ref(storageAs(uid),
            `${TENANT}/documents/client-1/receipts/forged.pdf`), PDF,
        { contentType: "application/pdf" }));
      }
    });

test("staff still write job files outside the documents folder",
    async () => {
      await assertSucceeds(uploadBytes(ref(storageAs("driver"),
          `${TENANT}/jobs/job-1/driver-signature.png`),
      new Uint8Array([0x89, 0x50, 0x4e, 0x47]), { contentType: "image/png" }));
    });

test("drivers upload and read back the photos they take; admins too",
    async () => {
      const JPEG = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
      const jpeg = { contentType: "image/jpeg" };
      // A box's photo straight after its scan (StoragePaths.jobPhoto).
      const shot = `${TENANT}/jobs/job-1/driver-photos/1764590000000.jpg`;
      await assertSucceeds(uploadBytes(ref(storageAs("driver"), shot), JPEG,
          jpeg));
      await assertSucceeds(getBytes(ref(storageAs("driver"), shot)));
      await assertSucceeds(uploadBytes(ref(storageAs("admin"),
          `${TENANT}/storageUnits/unit-1/exterior/a.jpg`), JPEG, jpeg));
      // Another tenant's folder stays shut.
      await assertFails(uploadBytes(ref(storageAs("driver"),
          `other-tenant/jobs/job-1/driver-photos/x.jpg`), JPEG, jpeg));
    });
