# 23 — Billing Feature Spec

> **As built** — billing starts **at the door**. When the client signs for a pickup, the units the
> driver scanned are invoiced for their first month together with the job's **once-off charges**
> (`onceOffZar`: transport (vehicle × 2 — collection + return delivery) + supplies + packing
> helper, recorded when booked; the job is stamped
> `invoicedIn` so it is never billed twice). Each unit then **renews monthly on the day it was
> collected** — not on the 1st. No pro-rating.
>
> **Open decision (TODO in `functions/src/billing.js`):** whether to keep this per-unit cycle,
> pro-rate the first and last period, or move every client to a cycle that starts on the 1st.

## Purpose
Charge each client monthly for what we store, and let them see what they owe and how to pay.
Invoices are issued by a Cloud Function. Clients pay one **online through Paystack** (card,
Instant EFT, Capitec Pay) — a webhook then settles it — or by **EFT**, which an admin records. The
app never computes an invoice, changes an amount, or marks its own invoice paid.

---

## Model (matches the website)

- Storage is charged **per unit per month**. Each `StorageUnit` records `priceKey` and
  `monthlyRateZar` when registered, so a price change reaches stored goods only through a
  **price notice** (see *Price changes* below).
- Billable statuses: `inTransit`, `inStorage`, `pendingDelivery` (`StorageStatusX.isBillable`).
- Units with no recorded rate fall back to the current price list (`priceLists/{tenantId}`, or
  the generated defaults); units with no size are not billed and are counted as *unpriced*.
- **Storage is priced by volume.** One rate — `measuredItem.price`, Rand per m³ per month (Admin →
  Pricing → *Storage rate*, default R185) — and no minimum. A box costs its litres / 1000 × the
  rate; a listed loose item its standard size (length × width × height, cm → m³ to 2 decimals) ×
  the rate; both rounded up to the Rand and worked out whenever an admin saves the list. Anything
  not on the list is priced the same way from the size the client gives (checked, and re-measured
  if need be, by the driver at pickup). The rate is recorded on the unit like any other, so a new
  rate applies to units registered afterwards, and to stored ones after a price notice.
- Why R185: the facility is a 3 × 2 × 6 m unit (36 m³) at R2,000 a month. About 60% of it
  (21.6 m³) can be rented once there is a walkway and safe stacking height, so cost is R92.59/m³;
  R185 doubles it (100% markup). Break-even is about 10.8 m³ rented.
- Monthly from the day of collection, in advance, no contract, no minimum term, no discounts. Transport is priced
  **per trip** by vehicle and shown that way everywhere ("R650/trip"). A pickup pays for two trips — the collection
  and the return delivery — on the invoice raised at sign-off, as **separate lines** ("Collection · Small Van",
  "Return delivery · Small Van"); deliveries carry no fee. `bookPickup` writes the lines to `jobs.onceOffLines`
  (they add up to `onceOffZar`) and billing copies them onto the invoice; jobs booked before that are billed as one
  "once-off" line. There are **no subscription plans**.
- `StorageBill` (app) and `functions/src/billing.js` implement the same arithmetic.

---

## Designs

| Screen | Route | Design File |
|---|---|---|
| Client Billing | `/client/subscription` | `client_subscription_billing` |
| Admin client detail → Invoices | `/admin/clients/:clientId` | `admin_client_detail` |
| Admin Settings → EFT payment details | `/admin/settings` | — |

---

## Lifecycle

```
client signs at pickup     onJobUpdated (pickup → collected) → issueCollectionInvoice:
                           invoices/{clientId}_{YYYY-MM-DD}_{jobId}                status: open
                             one line per unit scanned, for its first month
                             + the job's once-off charges
                           each unit: billingStart = today, billedThrough = +1 month
                           + notification invoiceReady to the client (push)
onInvoiceCreated           filing.fileInvoice: invoice PDF → Storage, pdfPath, email with the
                           PDF attached (mail/invoice-{id})
06:00 SAST daily           dailyInvoices: per client, units whose billedThrough has passed
                           → invoices/{clientId}_{YYYY-MM-DD}, each unit +1 month
                           (also sweeps up units in storage that were never billed, and
                           once-off charges a failed sign-off invoice left behind)
client pays online         Pay now → Paystack checkout → paystackWebhook → status: paid
  or by EFT                quoting the reference, e.g. INV-20261214-7K3QX9
admin (EFT only)           Mark paid (optional note)  → status: paid
                           or Void (reason required)  → status: voided
onInvoiceUpdated           recomputes Client.subscriptionStatus; "payment received" to client;
                           paid → filing.fileReceipt: receipt PDF (RCT-…) → Storage,
                           receiptPath + receiptNumber, email with the PDF (mail/receipt-{id})
07:00 SAST daily           dailyBillingSweep: open + past dueAt → client pastDue;
                           due in 2 days → reminder; overdue → notice (once) + admin count
```

- **The booking is an estimate.** Until the client signs, the pickup's items can be added,
  removed or re-sized (`amendPickup`, see `20_PICKUPS.md` → Changing a pickup). The sign-off
  screen shows the final list, each item's monthly price, the total and the first invoice amount;
  the signature is the client's agreement to it, and the sign-off invoice bills exactly that list.
- An invoice is due 7 days after it is issued (`INVOICE_DUE_DAYS`).
- What is billed: units in a billable status that are **signed for**. A unit scanned onto the truck
  but not yet signed for is not billed; a unit marked **not collected** at the door is cancelled
  and never billed.
- A month runs to the same day next month (31 Jan → 28 Feb → 31 Mar). A unit returned mid-period
  is not refunded; one still with us on its renewal day (even awaiting delivery) is billed a
  further month — see the open decision above.
- One transaction writes the invoice, each unit's `billedThrough` and each charged job's
  `invoicedIn`, and invoice ids are deterministic, so a retried trigger or a re-run never bills
  twice. Settled invoices are final (rules reject any further change).
- Invoices no longer wait for EFT details in Settings — clients can pay online.
- **A past-due account can't place new orders**: `bookPickup` and `requestDelivery` refuse it
  (and cancelled / closed accounts) until the overdue invoice is settled (`orderBlock`,
  `functions/src/store.js`).

---

## Firestore: `invoices/{clientId}_{YYYY-MM-DD}[_{jobId}]`

```
tenantId, clientId
reference: String          // INV-{YYYYMMDD}-{account number}[-{2 of the job ref}]
description: String        // "Storage — 14 Dec 2026 to 13 Jan 2027"
amount: number             // Rand, VAT inclusive
currency: 'zar'
status: PaymentStatus      // open | paid | voided  (uncollectible reserved)
lines: [{ unitId, qrCodeId, label, priceKey, rateZar, periodStart, periodEnd }]
jobId?: String             // the pickup whose sign-off raised it
unitCount, unpricedUnitCount
periodStart, periodEnd (earliest / latest across lines), dueAt (issued + 7 days)
paidAt?, paidBy? (admin uid, or 'paystack'), paymentNote?, voidReason?
pdfPath?                   // the filed invoice PDF (functions only)
receiptNumber?, receiptPath? // RCT-… and the filed receipt, once paid (functions only)
isDeleted, createdAt, updatedAt
```

Model: `Invoice` / `InvoiceLine` (`lib/core/models/invoice.dart`).

### Client billing status (`Client.subscriptionStatus`)

Written only by the functions (rule 25), never by the app:

| Status | Meaning |
|---|---|
| `incomplete` | No invoice yet (nothing stored) |
| `active` | No overdue invoices |
| `pastDue` | An open invoice is past its due date |
| `cancelled` | Set by ops; the functions leave it alone |

---

## Rules

- `invoices`: clients read their own; admins read all and may only move an **open** invoice to
  `paid` or `voided`, touching only `status, paidAt, paidBy, paymentNote, voidReason, updatedAt`.
  Nobody creates or deletes invoices from a client.
- `payments/{reference}`: admins read; written only by `paystackWebhook`.
- `tenants/{tenantId}.paymentInstructions` (≤ 500 chars) is public like the rest of that doc —
  bank details only.

---

## Client Billing screen (`/client/subscription`)

- **Monthly Storage** — `StorageBill` of the client's units, one line per unit.
- **Billing card** — status chip and the **how-to-pay panel**: amount due across open invoices,
  due date, **Pay now** for the oldest open invoice (`PayNowButton`), then the EFT reference
  (copyable) and the tenant's payment instructions; "all paid up" when nothing is open.
- **Latest order** — `LatestOrderCard`: the newest order (not a supply drop-off), its status,
  monthly and once-off totals and its invoice's status; opens the order.
- **Invoices** — `InvoiceTable`: reference, amount, due, status chip (`invoiceStatus()`:
  Unpaid / Overdue / Paid / Void / Written off), *Pay online* on open ones, *Invoice PDF* (the
  filed `pdfPath`, or `printInvoice` for invoices filed before PDFs were stored) and *Receipt
  PDF* once paid.
- **Receipts** — paid invoices, newest first (`receiptsFrom()`): receipt number, amount, date,
  how it was paid (`paymentMethodLabel()`), and the PDF.
- **Price List** — live prices.

The order page (`/client/orders/:jobId`) has an **Invoice** card for the order's invoice
(`invoiceForOrder()`: by `job.invoicedIn`, or an id ending `_{jobId}`) with its status, Pay now
and the PDFs; the Orders list shows an *Invoice paid / unpaid / overdue* chip. Helpers:
`lib/features/billing/utils/invoice_status.dart`; buttons: `InvoiceDocumentButtons`.

## Admin

- Client detail: *Billing* card shows monthly storage and the outstanding amount; the
  *Invoices* table adds *Mark paid…* and *Void…* on open invoices (`InvoiceActions`). The job
  history shows each order's invoice status and contract (signed PDF).
- Job sheet (`/admin/jobs`): the order's invoice — reference, amount, status, how it was paid,
  PDFs — and the contract's signatures with the signed PDF.
- Settings → Business details: *EFT payment details* (`BusinessSettings.paymentInstructions`).
- Reports: *Monthly Storage Revenue* = every billable unit at its rate.

---

## Repository & providers

```dart
abstract class SubscriptionRepository {
  Stream<List<Invoice>> watchInvoices(String tenantId, String clientId);
  Future<Uri> startPayment(Invoice invoice, {String? returnUrl});   // checkout address
  Future<void> markPaid(Invoice invoice, {required String actorId, String? note});
  Future<void> voidInvoice(Invoice invoice, {required String actorId, required String reason});
}
```
Both writes run in a transaction that re-checks the invoice is still open and writes an
`AuditEvent` (`invoicePaid` / `invoiceVoided`).

```
myInvoicesProvider                 client's invoices
clientInvoicesProvider(clientId)   admin view
invoiceActionsProvider             startPayment / markPaid / voidInvoice
```

---

## Documents: invoice, receipt, contract (PDF)

`functions/src/documents.js` renders them (pdfkit, built-in Helvetica — no fonts to bundle;
colours from the design tokens, tested); `functions/src/filing.js` files and sends them.

| Document | When | Filed at | Recorded on | Email |
|---|---|---|---|---|
| Invoice | `onInvoiceCreated` | `{tenantId}/documents/{clientId}/invoices/{invoiceId}.pdf` | `invoice.pdfPath` | `mail/invoice-{id}`, if *Invoices* email is on |
| Receipt | invoice → paid | `…/receipts/{invoiceId}.pdf` | `receiptPath`, `receiptNumber` (`RCT-` + the invoice reference) | `mail/receipt-{id}`, if *Invoices* email is on |
| Storage contract | pickup → `collected` | `…/contracts/{jobId}.pdf` | `job.contractPath` | `mail/contract-{jobId}`, always |

- Each step is idempotent: a document whose path is set isn't filed again, and the mail ids are
  fixed, so a retried trigger never sends twice.
- Mail docs carry `attachments: [{filename, storagePath, contentType}]`; `onMailCreated`
  (`src/mailer.js`) downloads each from the bucket and attaches it (max 5). Email is off until
  SMTP is set up — the mail docs queue, and everything is in the app meanwhile.
- No Firebase ids in the PDFs: account `SB-…`, order `PU-…`, driver E-ID `DRV-…`.
- `storage.rules`: no app writes under `documents/`; the client reads their own folder,
  admins read all, drivers none. The app opens them through `DocumentRepository.link()`.
- Account closure purges the folder with the rest after the 5-year retention
  (`purgedJobPatch` / `purgedInvoicePatch`, `src/closure.js`).

## Price changes

`functions/src/repricing.js` (`announcePriceChange`), `src/filing.js` (`filePriceNotice`).

```
admin saves the list      new orders use it at once (each unit records its rate at booking)
Admin → Pricing           "Items in storage are on older prices": N items at M clients, how
                          many go up / down (announcePriceChange, preview)
Send price notices        per client, one transaction: priceNotices/{id} + each unit's
                          rateChange {rateZar, effectiveFrom, noticeId} + AuditEvent
                          priceNoticeSent
onPriceNoticeCreated      notice PDF → {tenantId}/documents/{clientId}/notices/{id}.pdf,
                          pdfPath; in-app notice priceChange (→ Billing); email with the PDF —
                          always, like the contract
renewal on/after the day  buildInvoice bills rateChange.rateZar; issueDueInvoice makes it the
                          unit's monthlyRateZar and clears rateChange
```

- **When a new price starts, per item:** higher — its first renewal at least
  `PRICE_NOTICE_DAYS` (30) days after the notice; lower — its next renewal. Items move on
  their own cycles, so one notice can list several dates.
- Only stored, billed items with a recorded rate are re-priced (`inTransit`, `inStorage`,
  `pendingDelivery` with `billedThrough`). Booked pickups keep the price they were quoted;
  a later notice picks them up once they're stored.
- A change announced and then reversed before it starts is **withdrawn** on the next notice
  ("No change"); a change already announced isn't announced again.
- Clients see current notices on Billing (`PriceNoticeCard`, with the PDF) until a month after
  the last change starts. The returns screen's *Still to pay* uses the noticed rate.
- The storage contract (terms version 2026-12-02) and strongbox.co.za/terms state this.

## Online payments (Paystack)

`functions/src/payments.js`. The `invoices` docs stay the source of truth; Paystack only tells us
when one has been paid.

```
Pay now                    createInvoicePayment (client callable): own invoice, still open →
                           Paystack /transaction/initialize for exactly the invoice amount,
                           a fresh reference per attempt (INV-202612-7K3QX9-<time>-<rand>),
                           metadata.invoiceId → returns the checkout address
checkout                   on Paystack's page; the client returns to the billing page
paystackWebhook            signature checked (HMAC-SHA512, secret key) → charge re-read from
                           Paystack /transaction/verify → one transaction:
                             payments/{reference} created (so a repeat event does nothing)
                             invoice open + amount and currency match → paid,
                               paidBy 'paystack', paymentNote, AuditEvent invoicePaid
onInvoiceUpdated           as for an EFT: "payment received" + billing status
```

- We absorb the processing fee: the client is charged exactly `invoice.amount`.
- A confirmed charge that cannot be applied is still recorded in `payments`, with `outcome`
  `alreadySettled` (invoice already paid or voided — `needsRefund: true`), `mismatch` (wrong
  amount or currency — invoice left open) or `unmatched` (no such invoice), and admins get a
  `systemAlert`. Refunds are made in the Paystack dashboard.
- A declined or abandoned checkout changes nothing; the invoice stays open.
- Secret `PAYSTACK_SECRET_KEY` (test or live key) and the webhook address are set up as in
  `functions/README.md`. Test invoices: `node scripts/test-invoice.cjs <client email> --yes`.
- Not built yet: paying at booking, and saving a card to charge each month automatically.

---

## Acceptance Criteria

- [x] First invoice at pickup sign-off; each unit renews monthly from that day, at its recorded rate
- [x] A retried trigger or a re-run never double-bills
- [x] Past-due and closed accounts can't place new orders
- [x] Client sees amount due, due date, EFT reference and bank details
- [x] Invoice PDF downloads with lines, total and how to pay
- [x] Admin marks paid / voids; settled invoices cannot change again
- [x] Overdue invoices turn the account `pastDue`; settling returns it to `active`
- [x] Client is notified when an invoice is issued and when payment is received
- [x] Invoice and receipt PDFs are filed and emailed as attachments; the client opens both in the app
- [x] Orders show their invoice's status; Billing shows the latest order, invoices and receipts
- [x] Client pays an open invoice online; it is settled only on a charge Paystack confirms
- [x] A repeated webhook never settles twice; a charge that can't be applied alerts admins
