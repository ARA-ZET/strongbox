const test = require("node:test");
const assert = require("node:assert/strict");
const { planAmendment, amendRole, measuredPrice, CONTRACT_RESET } =
  require("../src/amend");

const catalog = {
  boxes: [
    { id: "small", label: "Small Box", monthlyZar: 195, active: true },
    { id: "large", label: "Large Box", monthlyZar: 395, active: true },
    { id: "old", label: "Old Box", monthlyZar: 100, active: false },
  ],
  looseItems: [
    { id: "desk", name: "Desk", monthlyZar: 110, active: true },
  ],
  measuredItem: { perM3Zar: 200, active: true },
};
const job = (fields) => ({ type: "pickup", status: "assigned",
  clientId: "client-1", driverId: "driver-1", tenantId: "t",
  storageUnitIds: ["u1", "u2"], scannedUnitIds: [], isDeleted: false,
  ...fields });
const units = (fields = {}) => new Map([
  ["u1", { status: "pendingPickup", priceKey: "small", monthlyRateZar: 195,
    label: "Small Box 1", ...fields.u1 }],
  ["u2", { status: "pendingPickup", priceKey: "small", monthlyRateZar: 195,
    label: "Small Box 2", ...fields.u2 }],
]);
const client = { uid: "c", role: "client", clientId: "client-1" };
const driver = { uid: "driver-1", role: "driver" };
const admin = { uid: "a", role: "admin" };
const atDoor = { status: "inProgress", arrivedAt: new Date() };
const refuses = (fn, code, pattern = /./) => assert.throws(fn,
    (error) => error.code === code && pattern.test(error.message));

test("a measured item is priced by its volume, with no minimum", () => {
  const rate = { perM3Zar: 200 };
  // 200 × 80 × 90 cm = 1.44 m³ → R288.
  assert.deepEqual(measuredPrice(200, 80, 90, rate),
      { volumeM3: 1.44, monthlyZar: 288 });
  // Rounded up to the Rand.
  assert.equal(measuredPrice(150, 70, 70, rate).monthlyZar, 148); // 0.74 m³
  // Small things pay only for their space.
  assert.deepEqual(measuredPrice(30, 30, 30, rate),
      { volumeM3: 0.03, monthlyZar: 6 });
  assert.equal(measuredPrice(1, 1, 1, rate).volumeM3, 0.01);
});

test("the client changes their pickup until the driver arrives", () => {
  for (const status of ["pendingConfirmation", "scheduled", "assigned"]) {
    assert.equal(amendRole(job({ status }), client), "client");
  }
  // On the way is still fine; at the door it's the driver's phone.
  assert.equal(amendRole(job({ status: "inProgress" }), client), "client");
  refuses(() => amendRole(job(atDoor), client), "failed-precondition",
      /driver has arrived/);
});

test("the driver changes it only at the door, before the signature", () => {
  assert.equal(amendRole(job(atDoor), driver), "driver");
  refuses(() => amendRole(job(), driver), "failed-precondition",
      /Check in as arrived/);
  refuses(() => amendRole(job({ status: "inProgress" }), driver),
      "failed-precondition");
  for (const status of ["collected", "completed"]) {
    refuses(() => amendRole(job({ status, arrivedAt: new Date() }), driver),
        "failed-precondition", /already signed for/);
  }
});

test("nobody changes someone else's pickup, a delivery or a dead job", () => {
  refuses(() => amendRole(job({ clientId: "client-2" }), client), "not-found");
  refuses(() => amendRole(job({ ...atDoor, driverId: "driver-2" }), driver),
      "not-found");
  refuses(() => amendRole(undefined, admin), "not-found");
  refuses(() => amendRole(job({ isDeleted: true }), admin), "not-found");
  refuses(() => amendRole(job({ type: "delivery" }), client),
      "failed-precondition");
  refuses(() => amendRole(job({ status: "cancelled" }), admin),
      "failed-precondition", /cancelled/);
  // An admin may, any time before the signature.
  assert.equal(amendRole(job(), admin), "admin");
  assert.equal(amendRole(job(atDoor), admin), "admin");
  refuses(() => amendRole(job({ status: "collected" }), admin),
      "failed-precondition");
});

test("added boxes and items take the list price, never the request's", () => {
  const plan = planAmendment({ add: { boxes: { large: 2 }, loose: { desk: 1 } },
    monthlyRateZar: 1 }, catalog, job(), units(), "client");
  assert.deepEqual(plan.add.map((u) => [u.priceKey, u.monthlyRateZar, u.type]),
      [["large", 395, "closed"], ["large", 395, "closed"],
        ["desk", 110, "open"]]);
  refuses(() => planAmendment({ add: { boxes: { old: 1 } } }, catalog, job(),
      units(), "client"), "invalid-argument", /price list/);
  refuses(() => planAmendment({ add: { boxes: { nope: 1 } } }, catalog, job(),
      units(), "client"), "invalid-argument");
  refuses(() => planAmendment({ add: { boxes: { small: 100 } } }, catalog,
      job(), units(), "client"), "invalid-argument");
  refuses(() => planAmendment({ add: { boxes: { small: -1 } } }, catalog,
      job(), units(), "client"), "invalid-argument");
});

test("anyone who may change the pickup adds an item by its size", () => {
  const sofa = { label: " Garden bench ", lengthCm: 200, widthCm: 80,
    heightCm: 90 };
  const plan = planAmendment({ add: { measured: [sofa] } }, catalog,
      job(atDoor), units(), "driver");
  assert.deepEqual(plan.add, [{
    priceKey: "measured", monthlyRateZar: 288, type: "open",
    label: "Garden bench (1.44 m³)", volumeM3: 1.44,
    dimensionsCm: { length: 200, width: 80, height: 90 },
  }]);
  // The client gives the size of their own item before the driver comes.
  assert.equal(planAmendment({ add: { measured: [sofa] } }, catalog, job(),
      units(), "client").add[0].monthlyRateZar, 288);
  // Nonsense sizes, no name, or the rate switched off.
  for (const wrong of [{ ...sofa, lengthCm: 0 }, { ...sofa, widthCm: 501 },
    { ...sofa, heightCm: 12.5 }, { ...sofa, label: " " }]) {
    refuses(() => planAmendment({ add: { measured: [wrong] } }, catalog,
        job(atDoor), units(), "driver"), "invalid-argument");
  }
  refuses(() => planAmendment({ add: { measured: [sofa] } },
      { ...catalog, measuredItem: { perM3Zar: 200, active: false } },
      job(atDoor), units(), "driver"), "invalid-argument");
});

test("the driver re-measures a loose item at the door", () => {
  const bed = { u1: { type: "open", priceKey: "queen-bed",
    monthlyRateZar: 317, label: "Queen Bed" } };
  const plan = planAmendment({ remeasure: [{ unitId: "u1", lengthCm: 200,
    widthCm: 160, heightCm: 70 }] }, catalog, job(atDoor), units(bed),
  "driver");
  // 200 × 160 × 70 cm = 2.24 m³ → R448 at R200/m³.
  assert.deepEqual(plan.remeasure, [{ unitId: "u1", fields: {
    priceKey: "measured", monthlyRateZar: 448, type: "open",
    label: "Queen Bed (2.24 m³)", volumeM3: 2.24,
    dimensionsCm: { length: 200, width: 160, height: 70 } } }]);
  // Measuring an own item again keeps its name, not the old volume.
  const own = { u1: { type: "open", priceKey: "measured",
    label: "Piano (1.17 m³)" } };
  assert.equal(planAmendment({ remeasure: [{ unitId: "u1", lengthCm: 150,
    widthCm: 60, heightCm: 140 }] }, catalog, job(atDoor), units(own),
  "admin").remeasure[0].fields.label, "Piano (1.26 m³)");
  // Only at the door (or by ops), only loose items, only sensible sizes.
  const size = { unitId: "u1", lengthCm: 100, widthCm: 100, heightCm: 100 };
  refuses(() => planAmendment({ remeasure: [size] }, catalog, job(),
      units(bed), "client"), "invalid-argument", /driver checks/);
  refuses(() => planAmendment({ remeasure: [size] }, catalog, job(atDoor),
      units(), "driver"), "invalid-argument", /pick a box size/);
  refuses(() => planAmendment({ remeasure: [{ ...size, heightCm: 0 }] },
      catalog, job(atDoor), units(bed), "driver"), "invalid-argument");
  refuses(() => planAmendment({ remeasure: [{ ...size, unitId: "other" }] },
      catalog, job(atDoor), units(bed), "driver"), "invalid-argument");
  refuses(() => planAmendment({ remove: ["u1"], remeasure: [size] },
      catalog, job(atDoor), units(bed), "driver"), "invalid-argument");
});

test("items come off a pickup until they are signed for", () => {
  assert.deepEqual(planAmendment({ remove: ["u1", "u1"] }, catalog, job(),
      units(), "client").remove, ["u1"]);
  // Scanned onto the truck but not signed for — the driver can still take
  // it off.
  assert.deepEqual(planAmendment({ remove: ["u1"] }, catalog,
      job({ ...atDoor, scannedUnitIds: ["u1"] }),
      units({ u1: { status: "inTransit" } }), "driver").remove, ["u1"]);
  refuses(() => planAmendment({ remove: ["other"] }, catalog, job(), units(),
      "client"), "invalid-argument");
  refuses(() => planAmendment({ remove: ["u1"] }, catalog, job(),
      units({ u1: { status: "inStorage" } }), "admin"), "failed-precondition");
  refuses(() => planAmendment({ remove: ["u1"] }, catalog,
      job({ notCollectedUnitIds: ["u1"] }), units(), "driver"),
  "invalid-argument");
  // The last item can't be removed — that is a cancellation.
  refuses(() => planAmendment({ remove: ["u1", "u2"] }, catalog, job(),
      units(), "client"), "failed-precondition", /cancel it instead/);
  // …unless something replaces it.
  assert.ok(planAmendment({ remove: ["u1", "u2"],
    add: { boxes: { large: 1 } } }, catalog, job(), units(), "client"));
});

test("a re-sized item takes the new size's list price", () => {
  const plan = planAmendment({ resize: [{ unitId: "u1", priceKey: "large" },
    { unitId: "u2", priceKey: "small" }] }, catalog, job(), units(), "client");
  // u2 is already small: nothing to do for it.
  assert.deepEqual(plan.resize, [{ unitId: "u1", fields: { priceKey: "large",
    monthlyRateZar: 395, type: "closed", label: "Large Box" } }]);
  assert.equal(planAmendment({ resize: [{ unitId: "u1", priceKey: "desk" }] },
      catalog, job(), units(), "client").resize[0].fields.type, "open");
  refuses(() => planAmendment({ resize: [{ unitId: "u1", priceKey: "old" }] },
      catalog, job(), units(), "client"), "invalid-argument");
  refuses(() => planAmendment({ resize: [{ unitId: "u1",
    priceKey: "measured" }] }, catalog, job(), units(), "client"),
  "invalid-argument");
  refuses(() => planAmendment({ remove: ["u1"],
    resize: [{ unitId: "u1", priceKey: "large" }] }, catalog, job(), units(),
  "client"), "invalid-argument");
  refuses(() => planAmendment({ resize: [{ unitId: "u1", priceKey: "large" }] },
      catalog, job(), units({ u1: { status: "inStorage" } }), "admin"),
  "failed-precondition");
});

test("an empty change is refused", () => {
  refuses(() => planAmendment({}, catalog, job(), units(), "client"),
      "invalid-argument", /Nothing to change/);
  refuses(() => planAmendment({ resize: [{ unitId: "u2", priceKey: "small" }] },
      catalog, job(), units(), "client"), "invalid-argument");
});

test("changing the list resets the contract: both signatures and the send",
    () => {
      assert.deepEqual(Object.keys(CONTRACT_RESET).sort(), [
        "clientConfirmMethod", "clientSignatureUrl", "clientSignedAt",
        "clientSignedOn", "contractSentAt", "driverSignatureUrl",
        "driverSignedAt", "driverSignerName", "recipientName",
      ]);
      assert.ok(Object.values(CONTRACT_RESET).every((v) => v === null));
    });
