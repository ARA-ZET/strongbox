# 22 — Notifications Feature Spec

## Purpose
Deliver timely, role-appropriate notifications to admin, drivers, and clients via in-app (real-time bell), push (FCM), and email (Cloud Functions). Users control their own preferences. Notifications are never deleted — they accumulate as a log.

> **As built (Stage 7)** — where this spec and the code differ, the code wins:
> - Docs use `userId` (not `recipientId`); `userId: null` is an alert to **all admins**.
>   Functions also write `route` (where a tap goes) and `isDeleted`.
> - Types: `NotificationType` in `app_enums.dart` (mirrored in `functions/src/constants.js`).
>   Unknown types parse as `systemAlert`.
> - Tokens live in `users/{uid}.fcmTokens` (a list — one per device), added on sign-in and
>   removed on sign-out (`PushNotifications` provider). Web needs `FCM_VAPID_KEY`.
> - One function, `onNotificationCreated`, does push **and** email. Email preferences are the
>   existing `NotificationPrefs` booleans (`pickupStartedEmail`, `deliveryCompletedEmail`,
>   `invoiceReadyEmail`, `storageThresholdEmail`); SMS toggles are stored but not sent yet.
> - Email is queued in `mail/{id}`; the `onMailCreated` function sends it over SMTP (secret
>   `SMTP_URL`) and records `delivery.state` on the doc.
> - Only admins may address a notification to a person; anyone signed in may raise a
>   `systemAlert` to admins. Recipients may only change `isRead` / `readAt`.
> - Inboxes: drivers `/driver/notifications`, clients `/client/notifications` (inbox above
>   preferences), admins *System alerts* atop `/admin/notifications`.

---

## Who gets what (as built)

Every step of an order tells the people it affects. The messages are pure functions
(`functions/src/messages.js` → `jobCreatedMessages` / `jobUpdatedMessages`,
`src/reminders.js`), run by `onJobCreated` / `onJobUpdated` and the schedules, and tested
in `functions/test/messages.test.js` / `reminders.test.js`. **Bold** = high priority.

| Step | Client | Driver | Admins |
|---|---|---|---|
| Client books a pickup / delivery | `bookingReceived` | — | `bookingReceived` "to confirm" |
| Admin confirms / declines | `bookingConfirmed` / **`bookingDeclined`** | — | — |
| Driver assigned (or reassigned to B) | — | **`jobAssigned`** (B) | — |
| Driver taken off a job (A) | — | **`jobReassigned`** (A) | — |
| Date or time window moved (admin → Change date; either half of a supplies-first pair) | `jobRescheduled` | **`jobRescheduled`** | — |
| Visit couldn't be finished, rebooked (admin → Rebook for another day) | `jobRescheduled` "Your … is rebooked" | **`jobRescheduled`** | — |
| Evening before (17:00 SAST, `dailyReminders`) | `jobReminder` (what to have ready) | `jobReminder` (tomorrow's run) | — |
| Driver on the way / arrived | `driverEnRoute` / **`driverArrived`** | — | — |
| Pickup items changed (`amendPickup`) | **`pickupChanged`** if it was already sent / signed | **`pickupChanged`** when the client changed it | — |
| Driver sends the contract to the client's phone | **`contractToSign`** → `/client/orders/:jobId/contract` | — | — |
| Client signs on their phone | — | **`contractSigned`** (countersign now) | — |
| Pickup signed for (`collected`) | `pickupConfirmed`, then `contractSigned` with their copy | — | `pickupConfirmed` "N collected (M not there)" |
| Units received / delivery done / supplies dropped | `unitsReceived` / `deliveryCompleted` / `suppliesDelivered` | — | `jobCompleted` |
| Cancelled by us / by the client | **`jobCancelled`** / `jobCancelled` | **`jobCancelled`** | `jobCancelled` (client cancelled) |
| Invoice issued | `invoiceReady` (email: the invoice PDF) | — | — |
| Invoice due in 2 days (`dailyBillingSweep`) | `invoiceReady` reminder | — | — |
| Invoice overdue | **`invoiceOverdue`** (once) | — | **`invoiceOverdue`** daily count |
| Invoice paid | `invoicePaid` (email: the receipt PDF) | — | `paymentReceived` (online payments) |
| Driver reports an issue | — | — | `issueReported` |

Reminders and overdue notices use fixed notification ids (`createOnce`), so a re-run never
repeats them.

### Priority — "Action needed"

`AppNotification.priority` (`NotificationPriority.normal | high`) is set by
`messages.priorityFor()` and written on every notification (`store.notificationData()`);
push carries it in the FCM data payload. High = something the person has to act on now:

- **Client:** contract to sign, driver arrived, booking declined, cancelled by us, invoice
  overdue, pickup list changed after sending.
- **Driver:** job assigned, cancelled, rescheduled, reassigned, items changed, the client
  signed (countersign).
- **Admins:** overdue invoices.

How the app shows it:

- `ImportantAlerts` (`lib/features/notifications/widgets/important_alerts.dart`): up to three
  amber cards (Open / Dismiss) at the top of the client dashboard, the driver's Jobs and the
  admin dashboard — unread high-priority only (`importantNotificationsProvider`). The client
  dashboard skips one whose route its **To do** card already shows (`shownElsewhere`).
- Inbox rows: amber edge + "Action needed" pill; unread action-needed first.
- Bells: the badge turns red while an action-needed notification is unread.
- A high-priority push that arrives with the app open shows as a `MaterialBanner` that
  stays until View or Dismiss; normal ones are snackbars (`push_listener.dart`).

### Documents by email

Invoices, receipts and the signed contract go out **as PDF attachments** (`src/filing.js`,
see `23_BILLING.md` → Documents). Their notifications carry `emailSeparately: true`, so
`onNotificationCreated` pushes them but doesn't send a second, attachment-less email.
Invoice and receipt emails follow the client's *Invoices* email setting; the contract is
always emailed.

---

## Designs

| Screen | Route | Design File |
|---|---|---|
| Admin Notifications | `/admin/notifications` | `admin_notifications_alerts_center` |
| Client Notifications | `/client/notifications` | `client_team_notification_settings` |

---

## Notification Types (all defined as `NotificationType` enum)

| Type | Triggers | Recipients |
|---|---|---|
| `jobCreated` | New job created | Assigned driver, admin |
| `jobAssigned` | Driver assigned to job | Driver |
| `jobStarted` | Driver starts job | Client |
| `jobCompleted` | Job sign-off done | Client, admin |
| `jobCancelled` | Job cancelled | Client, driver, admin |
| `unitStatusChanged` | Unit status changes | Admin |
| `deliveryRequested` | Client submits delivery request | Admin |
| `driverEnRoute` | Driver starts transit to client | Client |
| `paymentDue` | Subscription renewal 3 days out | Client |
| `paymentFailed` | Stripe webhook: payment failed | Client, admin |
| `paymentSuccess` | Stripe webhook: invoice paid | Client |
| `issueReported` | Driver submits issue report | Admin |
| `subscriptionExpiring` | 7 days to trial/plan end | Client |
| `qrBatchGenerated` | New QR batch created | Admin (audit only) |
| `systemAlert` | Manual admin broadcast | All |

---

## Firestore Documents

```
notifications/{notificationId}
  tenantId: String
  recipientId: String           // uid of user who receives it
  type: NotificationType
  title: String                 // short title
  body: String                  // full message
  entityType: 'job' | 'unit' | 'subscription' | 'system'
  entityId: String?             // related job/unit/etc id
  isRead: Boolean
  createdAt: Timestamp
  readAt: Timestamp?
  channels: List<String>        // ['inApp', 'push', 'email']
  isDeleted: Boolean

notificationPrefs/{uid}
  push: {
    jobCreated: Boolean, jobCompleted: Boolean, ...
  }
  email: {
    jobCompleted: Boolean, paymentFailed: Boolean, ...
  }
```

---

## In-App Notifications (Bell)

### Bell Widget (all shells)
- Badge count: unread notifications
- `unreadCountProvider(uid)` → `StreamProvider<int>`
  - query: `where('recipientId', uid), where('isRead', false)`
- Tap bell → opens `NotificationsPanel` (admin: `/admin/notifications` full page; client: slide-over drawer)

### Notification List
- Grouped by date: Today / Yesterday / Earlier
- Each item:
  - Icon (type-based) with coloured background
  - Title (14px SemiBold)
  - Body preview (12px grey, 2 lines)
  - Timestamp (12px grey, relative: "2m ago")
  - Unread = `AppColors.surfaceContainer` background
  - Read = white background
- Tap → mark as read + navigate to related entity (if `entityId` provided)
- "Mark all read" action in header
- Read all: `notificationRepository.markAllRead(uid)`

---

## Admin: Notifications & Alerts Center

### Screen: `/admin/notifications`
- Full-page notification list
- Filter tabs: All | Unread | Jobs | System | Billing
- Each notification has entity link (e.g. "View Job" button)
- Admin-only: **System Alerts** section at top for critical events:
  - Overdue jobs (scheduled > 4h ago, still `scheduled`)
  - Failed payments (Stripe webhook)
  - Issue reports from drivers
  - Units with unlinked QR codes > 30 days old

### Alert Priority Badges
- Critical (red): payment failed, job overdue > 12h
- Warning (amber): job not assigned > 2h, trial ending
- Info (grey): standard job notifications

---

## Push Notifications (FCM) — in the notification bar (as built)

Every notification is pushed to each of the recipient's devices
(`users/{uid}.fcmTokens`) and **lands in the phone's notification bar whether the app is open
or not**. Supported: the website on a phone or computer (Chrome / Edge / Firefox; iPhone only
once the site is added to the Home Screen — Safari's rule for web push) and the Android app.
iOS app: not set up (needs the Push capability and an APNs key — see below).

### The push (`functions/src/push.js` → `pushMessage()`, tested)
- `notification` {title, body} — so with the app closed or in the background the phone shows
  it by itself.
- `data` {route, notificationId, entityType, entityId, priority} — where a tap goes.
- `android.notification`: channel **`action_needed`** (high priority: pops up with sound) or
  **`updates`**, the StrongBox status-bar icon `ic_notification`, the accent colour, `tag`.
- `webpush`: `Urgency` header, the app icon, the monochrome **badge** (`/icons/badge-96.png`,
  Android Chrome's status bar), `requireInteraction` for action-needed (stays until dismissed),
  `fcmOptions.link` = the page to open.

### Android channels
`NotificationChannels` (`lib/core/constants/notification_channels.dart`, ids mirrored in
`ANDROID_CHANNEL`, `functions/src/constants.js`; `test/core/notification_channels_test.dart`
keeps them in step). The app creates both at start-up; users can tune each in Android
Settings → Notifications → StrongBox:

| Channel | Importance | Gets |
|---|---|---|
| Action needed (`action_needed`) | High — heads-up + sound | `priority: high` notifications |
| Updates (`updates`) | Default — notification bar + sound | everything else (also the manifest's fallback channel) |

### Turning them on (`PushPermissionBanner`)
- **Android app:** asks at sign-in and at each launch until allowed (Android 13+:
  `POST_NOTIFICATIONS`). firebase_messaging on Android only ever reports *authorized* or
  *denied*, never "not asked yet", so the app reads *denied* there as "not granted yet"
  (`FirebasePushRepository.statusFor`) — otherwise it never asks and never registers the
  phone. Android itself stops showing the prompt after two refusals.
- **Website:** browsers only prompt from a tap, so a "Turn on notifications" card sits atop the
  client dashboard, the driver's Jobs and the admin dashboard (with **Not now** — hidden until
  the app is next opened, `pushPromptDismissedProvider`) and on each Notifications page.
- **Website on an iPhone:** Safari allows notifications only from a Home Screen app, so the
  card explains *Share → Add to Home Screen* and opening StrongBox from there
  (`SystemNotificationRepository.needsHomeScreenInstall`).
- **Blocked:** the Notifications page says where to turn them back on. Coming back to the app
  after switching them on in Settings registers the device at once
  (`PushNotifications.recheck`, on resume — never prompts).
- **No device registered = no push.** `onNotificationCreated` pushes only to
  `users/{uid}.fcmTokens`, saved once permission is granted. A phone that never allowed
  notifications gets them in the in-app bell only.

### While the app is open
FCM hands the push to the app instead of showing it (`onForegroundMessage`). `PushListener`
puts it in the notification bar itself through `SystemNotificationRepository`
(`lib/repositories/system_notification_repository.dart`):
- **Android** — `flutter_local_notifications`, same channel, icon and colour.
- **Web** — `ServiceWorkerRegistration.showNotification` on the push service worker
  (`web_notifications.dart`); `web/firebase-messaging-sw.js` handles the tap: focuses the
  open app and posts the route, or opens the app at that page.
- Action-needed pushes **also** get the in-app `MaterialBanner` (View / Dismiss). Where the
  notification bar isn't available (permission off, iOS app, desktop app) a routine push
  falls back to a snackbar.

### On tap
- Shown by FCM (app closed / background): `onMessageOpenedApp` / `getInitialMessage` → route;
  on the web the service worker opens `fcmOptions.link`.
- Shown by the app: `SystemNotificationRepository.onTap` / `launchRoute` → route.

### Icons
`packages/brand/notification-icon.svg` (the favicon's carton as a white silhouette) →
`node packages/brand/build.mjs` → `res/drawable/ic_notification.xml` (Android status bar) and
`app/web/icons/badge-96.png` (web badge). The OS tints them; only the shape counts.

### iOS app (not set up)
Needs, in Xcode: Push Notifications capability + Background Modes → Remote notifications; an
APNs auth key uploaded in Firebase Console → Cloud Messaging; and
`FirebaseMessaging.setForegroundNotificationPresentationOptions(alert: true, ...)` so pushes
show while the app is open. Until then the iOS app gets no push (the website on an iPhone
does, once added to the Home Screen).

---

## Email Notifications (Cloud Functions)

### Trigger
- Firestore `onCreate` on `notifications/{id}` where `channels` contains `'email'`
- Cloud Function: `sendEmailNotification`

### Templates (Nodemailer or SendGrid)
| Type | Subject | Template |
|---|---|---|
| `jobCompleted` (pickup) | "Your items have been collected" | Pickup confirmation with unit list |
| `jobCompleted` (delivery) | "Your delivery is complete" | Delivery confirmation with signature thumbnail |
| `driverEnRoute` | "Your driver is on the way" | Driver name + ETA window |
| `paymentFailed` | "Action required: Payment failed" | Update payment link |
| `paymentSuccess` | "Invoice paid — receipt attached" | Invoice amount + download link |
| `subscriptionExpiring` | "Your StrongBox trial ends in 7 days" | Upgrade CTA |

### Email Check
- Check `notificationPrefs/{uid}.email.{type}` before sending
- Use `users/{uid}.email` as recipient

---

## Notification Preferences UI

### Admin
- No preferences screen — admins receive all system alerts

### Client (`/client/notifications`)
- Toggle groups:
  - **Delivery updates**: Driver on way / Delivery completed
  - **Storage updates**: Item picked up / Status changed
  - **Billing**: Payment due / Payment failed / Invoice ready
- Per-channel (push / email) toggles per group
- "Save" → `userRepository.updateUser(uid, {notificationPrefs: ...})`

### Driver
- In `/driver/account` → Notifications section:
  - New job assigned: push only
  - Job reminders (30 min before): push only

---

## Providers

```dart
notificationsProvider(uid)          → StreamProvider<List<Notification>>
unreadCountProvider(uid)            → StreamProvider<int>
notificationPrefsProvider(uid)      → StreamProvider<NotificationPrefs>
notificationPrefsNotifier           → AsyncNotifier
  // handles save
markNotificationReadNotifier        → AsyncNotifier
```

---

## Business Rules

- Notifications are append-only — never updated or deleted (soft delete only for user "dismiss")
- Push is only sent if FCM token is registered and user has granted permission
- Email is only sent if `notificationPrefs.email.{type} == true`
- Admin always receives job and system notifications regardless of preferences
- Failed push delivery is logged but does not block the Firestore write

---

## Acceptance Criteria

- [ ] Bell badge updates in real time when new notifications arrive
- [ ] Tapping a notification navigates to the related entity
- [ ] "Mark all read" clears the badge and marks all as read in Firestore
- [x] Every push shows in the phone's notification bar — app closed, in the background or open (website + Android app)
- [x] Action-needed pushes use the high-importance Android channel / stay on screen on the web
- [ ] Driver receives push notification within 5 seconds of job assignment
- [ ] Client receives push when driver starts transit to their address
- [ ] Email is sent for `jobCompleted` and `paymentFailed` events
- [ ] Client can toggle notification preferences and changes persist
- [ ] Admin sees critical alert banner for overdue or failed-payment events
- [ ] No notification is ever permanently deleted
