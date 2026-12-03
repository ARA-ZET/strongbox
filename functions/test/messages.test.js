const test = require("node:test");
const assert = require("node:assert/strict");
const {
  jobCreatedMessages,
  jobUpdatedMessages,
  jobWhen,
  routeFor,
  priorityFor,
  wantsEmail,
  notificationEmail,
  welcomeEmail,
} = require("../src/messages");

const base = {
  tenantId: "strongbox-default",
  type: "pickup",
  status: "scheduled",
  clientId: "client-1",
  driverId: null,
  scheduledDate: new Date("2026-11-03T08:00:00Z"),
  timeWindow: "morning",
  address: { line1: "12 Long St", city: "Cape Town" },
  storageUnitIds: ["u1", "u2", "u3"],
};
const JOB_ID = "ab12cd34";

const types = (msgs) => msgs.map((m) => `${m.to}:${m.type}`);

test("dates read in SAST with the time window", () => {
  assert.equal(jobWhen(base), "Tue 3 Nov, morning");
});

test("an unassigned new job alerts admins; delivery requests say so", () => {
  assert.deepEqual(types(jobCreatedMessages(base, JOB_ID, "Thandi")),
      ["admins:jobScheduled"]);
  const delivery = jobCreatedMessages(
      { ...base, type: "delivery" }, JOB_ID, "Thandi");
  assert.deepEqual(types(delivery), ["admins:deliveryRequested"]);
  assert.match(delivery[0].title, /DL-[0-9A-Z]{6}/);
  assert.doesNotMatch(delivery[0].title, /AB12/i); // never the raw id
  assert.match(delivery[0].body, /^Thandi · 3 items · Tue 3 Nov, morning$/);
});

test("a job created with a driver goes straight to that driver", () => {
  const msgs = jobCreatedMessages({ ...base, driverId: "drv-1" }, JOB_ID, "");
  assert.deepEqual(types(msgs), ["driver:jobAssigned"]);
  assert.equal(msgs[0].userId, "drv-1");
  assert.equal(msgs[0].body, "Tue 3 Nov, morning · 12 Long St, Cape Town · 3 items");
});

test("reassigning tells the new driver and takes it off the old one's list",
    () => {
      const assigned = { ...base, status: "assigned", driverId: "drv-1" };
      assert.deepEqual(types(jobUpdatedMessages(base, assigned, JOB_ID)),
          ["driver:jobAssigned"]);
      const reassigned = { ...assigned, driverId: "drv-2" };
      const msgs = jobUpdatedMessages(assigned, reassigned, JOB_ID);
      assert.deepEqual(msgs.map((m) => `${m.userId}:${m.type}`),
          ["drv-2:jobAssigned", "drv-1:jobReassigned"]);
      assert.match(msgs[1].title, /taken off your list/);
      // Unassigned: only the old driver hears.
      assert.deepEqual(types(jobUpdatedMessages(assigned,
          { ...assigned, driverId: null, status: "scheduled" }, JOB_ID)),
      ["driver:jobReassigned"]);
    });

test("unrelated edits stay quiet", () => {
  const assigned = { ...base, status: "assigned", driverId: "drv-1" };
  // Unrelated edits stay quiet.
  assert.deepEqual(jobUpdatedMessages(assigned, { ...assigned, notes: "x" },
      JOB_ID), []);
});

test("a new date or window tells the client and the driver", () => {
  const assigned = { ...base, status: "assigned", driverId: "drv-1" };
  const moved = { ...assigned,
    scheduledDate: new Date("2026-11-04T08:00:00Z"), timeWindow: "afternoon" };
  const msgs = jobUpdatedMessages(assigned, moved, JOB_ID);
  assert.deepEqual(types(msgs),
      ["client:jobRescheduled", "driver:jobRescheduled"]);
  assert.match(msgs[0].body, /now Wed 4 Nov, afternoon/);
  assert.match(msgs[1].title, /moved to Wed 4 Nov, afternoon/);
  // Same instant as a Firestore Timestamp: not a change.
  const sameDay = { ...assigned, scheduledDate: {
    toDate: () => new Date(base.scheduledDate) } };
  assert.deepEqual(jobUpdatedMessages(assigned, sameDay, JOB_ID), []);
  // Confirming with a new date: the confirmation already says when.
  const pending = { ...base, status: "pendingConfirmation" };
  assert.deepEqual(types(jobUpdatedMessages(pending,
      { ...moved, status: "scheduled", driverId: null }, JOB_ID)),
  ["client:bookingConfirmed"]);
});

test("the contract goes to the client's phone; their signature reaches the " +
  "driver", () => {
  const atDoor = { ...base, status: "inProgress", driverId: "drv-1",
    arrivedAt: new Date(), clientName: "Thandi" };
  const sent = { ...atDoor, contractSentAt: new Date() };
  const ask = jobUpdatedMessages(atDoor, sent, JOB_ID);
  assert.deepEqual(types(ask), ["client:contractToSign"]);
  assert.equal(priorityFor(ask[0]), "high");
  const signed = { ...sent, clientSignedAt: new Date(),
    clientSignedOn: "clientPhone" };
  const back = jobUpdatedMessages(sent, signed, JOB_ID);
  assert.deepEqual(types(back), ["driver:contractSigned"]);
  assert.equal(back[0].userId, "drv-1");
  assert.match(back[0].body, /^Thandi signed the contract for PU-/);
  assert.equal(priorityFor(back[0]), "high");
  // Signed on the driver's phone: the driver was holding it.
  assert.deepEqual(jobUpdatedMessages(atDoor, { ...atDoor,
    clientSignedAt: new Date(), clientSignedOn: "driverPhone" }, JOB_ID), []);
  // The list changed after signing (amendPickup resets the contract): the
  // client is told to sign again.
  const reset = { ...signed, contractSentAt: null, clientSignedAt: null,
    clientSignedOn: null, clientSignatureUrl: null };
  const again = jobUpdatedMessages(signed, reset, JOB_ID);
  assert.deepEqual(types(again), ["client:pickupChanged"]);
  assert.match(again[0].body, /contract was reset/);
  assert.equal(priorityFor(again[0]), "high");
  assert.deepEqual(types(jobUpdatedMessages(sent,
      { ...sent, contractSentAt: null }, JOB_ID)), ["client:pickupChanged"]);
});

test("priorities: what needs acting on now is high", () => {
  assert.equal(priorityFor({ to: "driver", type: "jobAssigned" }), "high");
  assert.equal(priorityFor({ to: "client", type: "driverArrived" }), "high");
  assert.equal(priorityFor({ to: "client", type: "invoiceOverdue" }), "high");
  assert.equal(priorityFor({ to: "client", type: "invoiceReady" }), "normal");
  assert.equal(priorityFor({ to: "client", type: "contractSigned" }), "normal");
  assert.equal(priorityFor({ to: "client", type: "jobCancelled",
    priority: "normal" }), "normal");
  const booking = jobCreatedMessages({ ...base, status: "pendingConfirmation" },
      JOB_ID, "Thandi");
  assert.deepEqual(booking.map(priorityFor), ["high", "normal"]);
});

test("a client booking asks admins to confirm and tells the client", () => {
  const booking = { ...base, status: "pendingConfirmation",
    suppliesFirst: true, helperHours: 2 };
  const msgs = jobCreatedMessages(booking, JOB_ID, "Thandi");
  assert.deepEqual(types(msgs), ["admins:jobScheduled", "client:bookingReceived"]);
  assert.match(msgs[0].title, /to confirm/);
  assert.match(msgs[0].body, /supplies first, 2h packing help/);
  // Its paired supply drop-off adds nothing of its own.
  assert.deepEqual(jobCreatedMessages({ ...booking, type: "supplyDrop",
    linkedJobId: "p1" }, "s1", "Thandi"), []);
});

test("confirming or declining a booking tells the client", () => {
  const pending = { ...base, status: "pendingConfirmation" };
  assert.deepEqual(types(jobUpdatedMessages(pending,
      { ...pending, status: "scheduled" }, JOB_ID)),
  ["client:bookingConfirmed"]);
  const declined = jobUpdatedMessages(pending,
      { ...pending, status: "cancelled", cancelReason: "Area not served." },
      JOB_ID);
  assert.deepEqual(types(declined), ["client:bookingDeclined"]);
  assert.match(declined[0].body, /Area not served/);
});

test("check-ins tell the client who is coming, then that they arrived", () => {
  const assigned = { ...base, status: "assigned", driverId: "drv-1" };
  const started = { ...assigned, status: "inProgress", departedAt: new Date() };
  const enRoute = jobUpdatedMessages(assigned, started, JOB_ID,
      { driverName: "Sipho" });
  assert.deepEqual(types(enRoute), ["client:driverEnRoute"]);
  assert.match(enRoute[0].body, /^Sipho \(E-ID DRV-[0-9A-Z]{6}\) is on the way/);
  const arrived = { ...started, arrivedAt: new Date() };
  assert.deepEqual(types(jobUpdatedMessages(started, arrived, JOB_ID)),
      ["client:driverArrived"]);
  // A delivery starting at the facility says nothing until it departs.
  const loading = { ...assigned, type: "delivery", status: "inProgress" };
  assert.deepEqual(jobUpdatedMessages({ ...assigned, type: "delivery" },
      loading, JOB_ID), []);
});

test("collection, receiving and completion reach the client", () => {
  const started = { ...base, status: "inProgress", driverId: "drv-1" };
  const collected = { ...started, status: "collected",
    scannedUnitIds: ["u1", "u2"], notCollectedUnitIds: ["u3"],
    recipientName: "Thandi" };
  const signed = jobUpdatedMessages(started, collected, JOB_ID);
  assert.deepEqual(types(signed),
      ["client:pickupConfirmed", "admins:pickupConfirmed"]);
  assert.match(signed[0].body, /^2 items collected/);
  assert.match(signed[1].body,
      /^2 items collected · 1 not there · signed by Thandi\./);
  const stored = { ...collected, status: "completed" };
  assert.deepEqual(types(jobUpdatedMessages(collected, stored, JOB_ID)),
      ["client:unitsReceived", "admins:jobCompleted"]);
  const delivered = jobUpdatedMessages(
      { ...started, type: "delivery" },
      { ...started, type: "delivery", status: "completed",
        recipientName: "Ann" }, JOB_ID);
  assert.deepEqual(types(delivered),
      ["client:deliveryCompleted", "admins:jobCompleted"]);
  assert.match(delivered[0].body, /signed for by Ann/);
  const supplies = jobUpdatedMessages({ ...started, type: "supplyDrop" },
      { ...started, type: "supplyDrop", status: "completed" }, JOB_ID);
  assert.deepEqual(types(supplies),
      ["client:suppliesDelivered", "admins:jobCompleted"]);
});

test("cancellation tells the client and the driver who had it", () => {
  const assigned = { ...base, status: "assigned", driverId: "drv-1" };
  const cancelled = { ...assigned, status: "cancelled",
    cancelReason: "Client away" };
  const msgs = jobUpdatedMessages(assigned, cancelled, JOB_ID);
  assert.deepEqual(types(msgs), ["client:jobCancelled", "driver:jobCancelled"]);
  assert.match(msgs[0].body, /Reason: Client away/);
  assert.deepEqual(types(jobUpdatedMessages(base,
      { ...base, status: "cancelled" }, JOB_ID)), ["client:jobCancelled"]);
});

test("a client's own cancellation is confirmed to them and tells ops and " +
  "the driver", () => {
  const assigned = { ...base, status: "assigned", driverId: "drv-1",
    suppliesFirst: true, linkedJobId: "drop-1" };
  const byClient = { ...assigned, status: "cancelled", cancelledBy: "client",
    cancelReason: "Moving next month" };
  const msgs = jobUpdatedMessages(assigned, byClient, JOB_ID);
  assert.deepEqual(types(msgs),
      ["client:jobCancelled", "admins:jobCancelled", "driver:jobCancelled"]);
  assert.match(msgs[0].title, /Your pickup is cancelled/);
  assert.match(msgs[0].body, /as you asked.*supply drop-off is cancelled/);
  assert.match(msgs[1].title, /^Client cancelled pickup PU-/);
  assert.match(msgs[1].body, /3 items · .*Moving next month/);
  assert.equal(msgs[1].entityId, JOB_ID);

  // Still awaiting confirmation: not "we couldn't confirm", no driver yet.
  const pending = { ...base, type: "delivery", status: "pendingConfirmation" };
  const early = jobUpdatedMessages(pending,
      { ...pending, status: "cancelled", cancelledBy: "client" }, JOB_ID);
  assert.deepEqual(types(early), ["client:jobCancelled", "admins:jobCancelled"]);
  assert.match(early[0].title, /Your delivery is cancelled/);

  // Its paired supply drop-off: only its driver hears about it.
  const drop = { ...assigned, type: "supplyDrop", storageUnitIds: [],
    linkedJobId: JOB_ID };
  assert.deepEqual(types(jobUpdatedMessages(drop,
      { ...drop, status: "cancelled", cancelledBy: "client" }, "drop-1")),
  ["driver:jobCancelled"]);
});

test("routes open a screen each role can see", () => {
  const job = { entityType: "job", entityId: "j1" };
  assert.equal(routeFor("driver", job), "/driver/jobs/j1");
  assert.equal(routeFor("client", job), "/client/orders/j1");
  assert.equal(routeFor("client", { entityType: "priceNotice",
    entityId: "n1" }), "/client/subscription");
  assert.equal(routeFor("client", { entityType: "job" }), "/client/orders");
  assert.equal(
    routeFor("client", { ...job, type: "contractToSign" }),
    "/client/orders/j1/contract");
  assert.equal(routeFor("admin", job), "/admin/jobs?job=j1");
  assert.equal(routeFor("admin", { entityType: "job" }), "/admin/jobs");
  assert.equal(routeFor("client", { entityType: "invoice", entityId: "i" }),
      "/client/subscription");
  assert.equal(routeFor("admin", { entityType: "client", entityId: "c1" }),
      "/admin/clients/c1");
  assert.equal(routeFor("driver", {}), "/driver/notifications");
  assert.equal(routeFor("driver", { entityType: "schedule" }), "/driver/jobs");
  assert.equal(routeFor("admin", { entityType: "clients" }), "/admin/clients");
});

test("email follows the client's preferences and app defaults", () => {
  const user = { role: "client", email: "a@b.co" };
  assert.equal(wantsEmail(user, "invoiceReady"), true);
  assert.equal(wantsEmail({ ...user,
    notificationPrefs: { invoiceReadyEmail: false } }, "invoiceReady"), false);
  assert.equal(wantsEmail(user, "jobCancelled"), false); // push only
  assert.equal(wantsEmail({ ...user, role: "driver" }, "jobStarted"), false);
  assert.equal(wantsEmail({ role: "client" }, "jobStarted"), false);
});

test("emails escape user content and link into the app", () => {
  const email = notificationEmail(
      { title: "<b>Hi</b>", body: "A & B", entityType: "invoice" },
      "/client/subscription");
  assert.equal(email.subject, "<b>Hi</b>");
  assert.match(email.html, /&lt;b&gt;Hi&lt;\/b&gt;/);
  assert.match(email.html, /A &amp; B/);
  assert.match(email.text, /View billing: https:\/\/app\.strongbox\.co\.za\/client\/subscription/);
  assert.match(welcomeEmail({ displayName: "Thandi Nkosi" }).subject,
      /Welcome to StrongBox, Thandi/);
});

test("due dates read without a weekday", () => {
  const { sastDay } = require("../src/messages");
  assert.equal(sastDay(new Date("2026-11-07T22:00:00Z"), { weekday: false }),
      "8 Nov");
});

test("a failed visit rebooked for another day tells the client and driver",
    () => {
      const atDoor = { ...base, status: "inProgress", driverId: "drv-1",
        departedAt: new Date(), arrivedAt: new Date() };
      const rebooked = { ...base, status: "assigned", driverId: "drv-1",
        scheduledDate: new Date("2026-11-05T08:00:00Z"),
        timeWindow: "afternoon" };
      const msgs = jobUpdatedMessages(atDoor, rebooked, JOB_ID);
      assert.deepEqual(types(msgs),
          ["client:jobRescheduled", "driver:jobRescheduled"]);
      assert.match(msgs[0].title, /pickup is rebooked/);
      assert.match(msgs[0].body, /couldn't finish.*Thu 5 Nov, afternoon/);
      assert.match(msgs[1].title, /rebooked for Thu 5 Nov, afternoon/);
      // A paired supply drop-off moved on its own is news to the client too.
      const drop = { ...base, type: "supplyDrop", linkedJobId: "p1",
        storageUnitIds: [], status: "assigned", driverId: "drv-1" };
      assert.deepEqual(types(jobUpdatedMessages(drop,
          { ...drop, scheduledDate: new Date("2026-11-02T08:00:00Z") },
          JOB_ID)), ["client:jobRescheduled", "driver:jobRescheduled"]);
    });

test("items not there at the door are left out of the counts", () => {
  const collected = { ...base, status: "collected", driverId: "drv-1",
    scannedUnitIds: ["u1", "u2"], notCollectedUnitIds: ["u3"] };
  const done = { ...collected, status: "completed" };
  const msgs = jobUpdatedMessages(collected, done, JOB_ID);
  assert.deepEqual(types(msgs),
      ["client:unitsReceived", "admins:jobCompleted"]);
  assert.match(msgs[0].body, /^2 items checked in/);
  // A pickup completes at the facility, not at the client's signature.
  assert.match(msgs[1].body, /2 items · all checked in at the facility/);
});

test("a finished supply drop-off speaks of supplies, not 0 items", () => {
  const drop = { ...base, type: "supplyDrop", storageUnitIds: [],
    status: "inProgress", driverId: "drv-1" };
  const msgs = jobUpdatedMessages(drop,
      { ...drop, status: "completed", recipientName: "Thandi" }, JOB_ID);
  const admin = msgs.find((m) => m.to === "admins");
  assert.match(admin.body,
      /^Packing supplies · signed for by the client \(Thandi\)/);
  assert.doesNotMatch(admin.body, /0 items/);
});
