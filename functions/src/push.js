/**
 * The FCM message a notification is pushed as — pure, tested.
 *
 * It carries a `notification` block, so with the app closed or in the
 * background the phone puts it in the notification bar by itself:
 *   - Android: in the "Action needed" or "Updates" channel by priority, with
 *     the StrongBox status-bar icon (res/drawable/ic_notification, from
 *     packages/brand/build.mjs) in the accent colour.
 *   - Browsers: web/firebase-messaging-sw.js shows it with the app icon and
 *     the monochrome badge (Android Chrome's status bar); an "Action
 *     needed" one stays on screen until dismissed. A tap opens its page.
 * With the app open, the app shows it in the notification bar itself
 * (app/lib/repositories/system_notification_repository.dart).
 */
const { APP_URL, PRIORITY, ANDROID_CHANNEL, ACCENT } = require("./constants");

/**
 * @param {{title: string, body: string, priority?: string,
 *   entityType?: string, entityId?: string}} n the notification doc
 * @param {{tokens: string[], notificationId: string, route: string,
 *   appUrl?: string}} target
 * @return {object} a `sendEachForMulticast` message
 */
function pushMessage(n, { tokens, notificationId, route, appUrl = APP_URL }) {
  const important = n.priority === PRIORITY.high;
  return {
    tokens,
    notification: { title: n.title, body: n.body },
    data: {
      route,
      notificationId,
      entityType: n.entityType || "",
      entityId: n.entityId || "",
      priority: important ? PRIORITY.high : PRIORITY.normal,
    },
    android: {
      // Delivered straight away even in Doze; how loudly it shows is the
      // channel's job.
      priority: "high",
      notification: {
        channelId: important ? ANDROID_CHANNEL.important :
          ANDROID_CHANNEL.normal,
        icon: "ic_notification",
        color: ACCENT,
        tag: notificationId,
      },
    },
    apns: { payload: { aps: { sound: "default" } } },
    webpush: {
      headers: { Urgency: important ? "high" : "normal" },
      notification: {
        icon: `${appUrl}/icons/Icon-192.png`,
        badge: `${appUrl}/icons/badge-96.png`,
        tag: notificationId,
        requireInteraction: important,
      },
      fcmOptions: { link: `${appUrl}${route}` },
    },
  };
}

module.exports = { pushMessage };
