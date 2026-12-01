# StrongBox Cloud Functions

Node 22, Firebase Functions v2, region `us-central1` (Firestore is in `nam5`).

| Function | Trigger | What it does |
|---|---|---|
| `onJobCreated` | `jobs/{id}` create | Unassigned job → alert to all admins; job created with a driver → that driver |
| `onJobUpdated` | `jobs/{id}` update | A notification for every step (`src/messages.js`; table in `docs/22_NOTIFICATIONS.md`) · **pickup signed for → first invoice, then the signed contract PDF** filed, the client notified and emailed it (`src/filing.js`) |
| `signContract` | Callable (the pickup's client) | The client signs the pickup's storage contract on their own phone, once the driver has sent it: checks the job (in progress, arrived, everything scanned and photographed, not signed), stores the signature PNG, records it, audits. See `src/contract.js` |
| `onIssueReported` | `issueReports/{id}` create | Alert to all admins |
| `onNotificationCreated` | `notifications/{id}` create | Stamps `route`; FCM push to every token on `users/{uid}.fcmTokens` (prunes dead ones) — built by `src/push.js`: shown in the notification bar, Android channel `action_needed` / `updates` by `priority`, status-bar icon, web badge; email to clients who opted in — skipped when `emailSeparately` (the document email goes instead) |
| `onClientCreated` | `clients/{id}` create | Welcome email (only for records with a login) |
| `onInvoiceCreated` | `invoices/{id}` create | Files the invoice PDF (`pdfPath`) and emails it attached (`src/filing.js`) |
| `onInvoiceUpdated` | `invoices/{id}` update | Recomputes the client's `subscriptionStatus`; paid → "payment received" to the client and admins (online), the receipt PDF filed (`receiptPath`, `receiptNumber`) and emailed attached |
| `amendPickup` | Callable (the pickup's client, its driver, or an admin) | Adds, removes or re-sizes a pickup's items before the client signs: the client until the driver arrives, the driver at the door. Prices come from the price list; an unlisted item is priced by its measured volume. See `src/amend.js` |
| `createInvoicePayment` | Callable (the client) | Opens a Paystack checkout for the caller's own open invoice, for exactly its amount; returns the checkout address |
| `paystackWebhook` | HTTPS (Paystack) | Checks Paystack's signature, re-reads the charge from Paystack, then marks the invoice paid (`paidBy: paystack`) with an audit event. Records every confirmed charge in `payments`; one that can't be applied (invoice already settled, wrong amount) alerts admins |
| `dailyInvoices` | 06:00 SAST daily | Renews every unit whose paid-for month has run out (one invoice per client per day), and sweeps up anything a sign-off left unbilled. The **first** invoice is raised by `onJobUpdated` when the client signs for a pickup: the units scanned + the job's once-off charges. Idempotent — deterministic ids, one transaction per invoice. See `src/billing.js` (and its TODO on the billing cycle) |
| `dailyBillingSweep` | 07:00 SAST daily | Open invoices past due → client `pastDue`; settled → `active`. Due in 2 days → reminder; newly overdue → notice to the client (once) and a daily count to admins (`src/reminders.js`) |
| `dailyReminders` | 17:00 SAST daily | Each client with a visit tomorrow: what to have ready; each driver: tomorrow's run (`src/reminders.js`) |
| `weeklyUnlinkedQrSweep` | 07:00 SAST Mondays | Alerts admins to QR labels unused for 30+ days |
| `onMailCreated` | `mail/{id}` create | Sends the email over SMTP (`SMTP_URL` secret), downloading any `attachments` (`{filename, storagePath, contentType}`, max 5) from the bucket; records `delivery` on the doc |
| `requestAccountClosure` / `cancelAccountClosure` | Callable (the client, or an admin for any client) | Schedules the account to close in 30 days (or cancels); notifies admins + client, emails the client |
| `closeAccountNow` | Callable (admins only) | Closes a pending account now, once nothing blocks it |
| `dailyClosureSweep` | 07:30 SAST daily | Closes accounts whose date has come (deletes the login, clears contact details, keeps records 5 years); alerts admins once if items/orders/invoices still block one; purges records past retention. See `src/closure.js` |
| `inviteDriver` / `resendInvite` | Callable (admins only) | Creates the driver's Auth login + `users/{uid}` (role driver, `invited: true`) and emails a password-setup link, also returned for the admin to copy. Refuses emails that already have an account |

The app never sends a push or email itself: it writes a `notifications` doc (or
the functions do), and `onNotificationCreated` delivers it. Unit statuses are
settled by the app in the job transaction — the functions only notify.

## Billing model

Invoices are the source of truth. Clients pay one online through Paystack
(**Pay now** → `createInvoicePayment` → checkout → `paystackWebhook` settles
it), or by EFT quoting the invoice reference (`INV-202611-AB12CD`), which an
admin marks paid (or voids) on the client page. Bank details come from
**Admin → Settings → EFT payment details**. See `src/payments.js` and
`docs/23_BILLING.md` → Online payments.

## Documents (PDF)

`src/documents.js` renders the invoice, receipt and storage contract with
**pdfkit** (pinned `0.20.2`; built-in Helvetica, so no fonts to bundle; colours
checked against `packages/tokens/tokens.json` in the tests). `src/filing.js`
saves each under `{tenantId}/documents/{clientId}/invoices|receipts|contracts/`,
records the path on its doc and queues the email with the PDF attached (fixed
mail ids, so retries never send twice). Contract terms come from
`packages/legal/contract_terms.json` → `node packages/legal/build.mjs` →
`src/contract-terms.g.json`. Until SMTP is set up the mail docs queue; the app
shows every document meanwhile. See `docs/23_BILLING.md` → Documents.

## One-time setup

1. **Blaze plan** (already on) — scheduled functions need Cloud Scheduler.
2. **Email** — step-by-step checklist (DNS fixes, SMTP details, deploy, test):
   **[docs/EMAIL_SETUP.md](../docs/EMAIL_SETUP.md)**. In short: `onMailCreated` sends every `mail` doc over SMTP and writes
   `delivery.state` (`SUCCESS` / `ERROR` + reason) back on it; the invite
   dialog shows that live. Set it up once:
   - Pick an SMTP provider (Brevo, Resend, SendGrid, Google Workspace, or
     the domain host's mail) and **verify `strongbox.co.za`** with it — add
     the SPF/DKIM DNS records it gives you, or mail lands in spam.
   - Store the connection as one secret (you type it; it never goes in git):
     ```sh
     firebase functions:secrets:set SMTP_URL --project strongbox-app
     # smtps://USER:PASSWORD@smtp.example.com:465   (URL-encode @ etc. in the password)
     ```
   - Optional: `MAIL_FROM` (default `StrongBox <info@strongbox.co.za>`) and
     `MAIL_REPLY_TO` in `functions/.env`. The From address must be one the
     provider has verified.
   - Redeploy functions. The emulator uses `functions/.secret.local`
     (`SMTP_URL=json://`), which builds messages without sending.
3. **Online payments (Paystack)** — both payment functions need the secret
   key, and every functions deploy fails until it exists:
   ```sh
   firebase functions:secrets:set PAYSTACK_SECRET_KEY --project strongbox-app
   # paste the key at the prompt: sk_test_… while testing, sk_live_… once live
   ```
   Then in the Paystack dashboard → Settings → API Keys & Webhooks, set the
   webhook URL (test and live each have their own field) to
   `https://us-central1-strongbox-app.cloudfunctions.net/paystackWebhook`.
   Leave the callback URL empty — the app supplies it. Going live = set the
   secret to the live key, redeploy functions, set the live webhook URL.
   To try it: `node scripts/test-invoice.cjs <client email> --yes` issues an
   open test invoice; pay it with a test card from Paystack's docs.
4. **Web push** — Firebase Console → Project settings → Cloud Messaging →
   *Web Push certificates* → generate a key pair. Save the public key as the
   GitHub **variable** `FCM_VAPID_KEY` (Settings → Secrets and variables →
   Actions → Variables). Without it the web app runs with push off.
5. **iOS push** (when shipping iOS) — upload an APNs key in the Firebase
   Console and enable *Push Notifications* + *Background Modes → Remote
   notifications* on the Runner target in Xcode.

## Develop & test

```sh
cd functions
npm install
npm test                # pure logic: billing maths, message copy, routes
npm run test:emulator   # triggers, firestore.rules + storage.rules on the emulators (Java 21+)
```

`npm run test:emulator` uses the `demo-strongbox` project id, so it never
touches the live project. CI runs both before deploying rules.

The default rates in `src/default-rates.g.json` are generated from
`packages/pricing/pricing.json` — run `node packages/pricing/build.mjs`.

## Deploy

Not part of CI yet — deploy from the repo root:

```sh
firebase deploy --only functions --project strongbox-app
```

The first deploy enables the Cloud Functions, Cloud Build, Artifact Registry,
Eventarc and Cloud Scheduler APIs and can take several minutes.
