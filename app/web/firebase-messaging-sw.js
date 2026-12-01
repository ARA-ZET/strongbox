// Background web push (FCM). The Firebase JS SDK registers this file at
// /firebase-messaging-sw.js when the app asks for a push token.
//
// Config comes from Firebase Hosting's reserved /__/firebase/init.js, so no
// keys live in the repo. That URL only exists on Firebase Hosting (including
// custom domains) — under `flutter run` background push is simply off.
//
// Keep the SDK version in step with firebase_core_web's
// supportedFirebaseJsSdkVersion.
importScripts("https://www.gstatic.com/firebasejs/11.9.1/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/11.9.1/firebase-messaging-compat.js");
importScripts("/__/firebase/init.js");

// Pushes carry a `notification` block, which the SDK shows by itself while
// the app is closed or in the background — with the icon, badge and tag
// from webpush.notification, and opening webpush.fcmOptions.link on a tap
// (all set by onNotificationCreated, functions/src/push.js).
firebase.messaging();

// While the app is open the SDK hands the push to the page instead, and the
// app shows it through this worker (lib/repositories/web_notifications.dart)
// so it still lands in the notification bar. Its tap comes here: focus the
// open app and tell it where to go, or open the app at that page.
// The SDK's own notifications carry FCM_MSG and are left to the SDK.
self.addEventListener("notificationclick", (event) => {
  const data = event.notification.data || {};
  if (data.FCM_MSG || typeof data.strongboxRoute !== "string") return;
  const route = data.strongboxRoute.startsWith("/") ?
    data.strongboxRoute : "/";
  event.notification.close();
  event.waitUntil((async () => {
    const windows = await clients.matchAll({
      type: "window", includeUncontrolled: true,
    });
    const app = windows.find((client) =>
      new URL(client.url).origin === self.location.origin);
    if (app) {
      await app.focus();
      app.postMessage({ type: "strongbox:open", route });
    } else {
      await clients.openWindow(route);
    }
  })());
});
