const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");

const { pushMessage } = require("../src/push");
const { ANDROID_CHANNEL, ACCENT } = require("../src/constants");

const target = { tokens: ["t1", "t2"], notificationId: "n1",
  route: "/client/orders/job-1/contract", appUrl: "https://app.test" };

test("an action-needed push pops up: its channel, urgency, stays on screen",
    () => {
      const message = pushMessage({ title: "Please sign your storage " +
        "contract", body: "Sipho sent it…", priority: "high",
      entityType: "job", entityId: "job-1" }, target);

      assert.deepEqual(message.tokens, ["t1", "t2"]);
      assert.deepEqual(message.notification, {
        title: "Please sign your storage contract", body: "Sipho sent it…" });
      assert.deepEqual(message.data, { route: target.route,
        notificationId: "n1", entityType: "job", entityId: "job-1",
        priority: "high" });
      assert.equal(message.android.priority, "high");
      assert.deepEqual(message.android.notification, {
        channelId: "action_needed", icon: "ic_notification", color: ACCENT,
        tag: "n1" });
      assert.deepEqual(message.webpush.headers, { Urgency: "high" });
      assert.equal(message.webpush.notification.requireInteraction, true);
      assert.equal(message.webpush.fcmOptions.link,
          "https://app.test/client/orders/job-1/contract");
    });

test("a routine push goes to Updates with the app icon and badge", () => {
  const message = pushMessage({ title: "Your driver is on the way",
    body: "" }, target);
  assert.equal(message.android.notification.channelId, "updates");
  assert.equal(message.data.priority, "normal");
  assert.equal(message.data.entityId, "");
  assert.deepEqual(message.webpush.headers, { Urgency: "normal" });
  assert.deepEqual(message.webpush.notification, {
    icon: "https://app.test/icons/Icon-192.png",
    badge: "https://app.test/icons/badge-96.png",
    tag: "n1",
    requireInteraction: false,
  });
});

test("the icons and channels it names exist in the app", () => {
  const app = path.join(__dirname, "..", "..", "app");
  for (const file of ["web/icons/Icon-192.png", "web/icons/badge-96.png",
    "android/app/src/main/res/drawable/ic_notification.xml"]) {
    assert.ok(fs.existsSync(path.join(app, file)), file);
  }
  const channels = fs.readFileSync(path.join(app, "lib", "core", "constants",
      "notification_channels.dart"), "utf8");
  for (const id of Object.values(ANDROID_CHANNEL)) {
    assert.ok(channels.includes(`id: '${id}'`), id);
  }
});

test("the icon colour is the design tokens' accent", () => {
  const tokens = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "..",
      "packages", "tokens", "tokens.json"), "utf8")).color;
  assert.equal(ACCENT.toUpperCase(), String(tokens.accent).toUpperCase());
});
