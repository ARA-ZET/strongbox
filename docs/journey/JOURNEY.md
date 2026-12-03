# StrongBox — End-to-End Journey (as built)

The journey from first visit to delivery, step by step, for the **client**,
**admin / ops** and **driver** — and what the system does at each step.
This is the source of truth for the flow; `strongbox-journey-v5.drawio` is
the same journey as a swimlane diagram. Where an older spec doc disagrees,
this file and the code win.

v1 boundaries: invoices paid online (Paystack: card, Instant EFT, Capitec Pay)
or by EFT (no saved cards or plans), push + email (no SMS), driver check-in buttons (no GPS tracking), no phone OTP, no
pro-rating, no insurance claims. See `01_PRODUCT_VISION.md` → v2 backlog.

---

## Status model

**Job** — `type`: `pickup` · `delivery` · `supplyDrop`

```
pendingConfirmation ──confirm──▶ scheduled ──assign──▶ assigned ──start──▶ inProgress
        │                                                                     │
        └──decline──▶ cancelled ◀──cancel (client or ops, before start)───────┤
                                                                              ▼
   pickup:   inProgress ──client signs──▶ collected ──last unit received──▶ completed
   delivery / supplyDrop:   inProgress ──client signs──▶ completed
```

Check-ins on the job: `departedAt` ("on my way") and `arrivedAt` ("arrived").

Moving a job: a confirmed job (`scheduled` / `assigned`) can be moved to another
day (admin → **Change date**). A job under way that can't be finished — nobody
home, no access, wrong address — is **rebooked** (admin → **Rebook for another
day**): `inProgress ──rebook──▶ assigned` (or `scheduled`) with its check-ins,
scans and any contract signatures cleared. A supplies-first drop-off always stays
at least a day before its pickup (`supplyDropFits`). `JobRepository.reschedule`.

**StorageUnit**

```
pendingPickup ─scan at door─▶ inTransit ─scan at facility─▶ inStorage
inStorage ─delivery requested─▶ pendingDelivery ─scan out─▶ inTransit ─signed─▶ delivered
inTransit (out for delivery, delivery cancelled or rebooked) ─checked back in─▶ inStorage / pendingDelivery
```

In words (`unit.statusLabel`, the same on every screen): awaiting pickup · in
transit (on its way in) · in storage · **delivery booked** (still on the shelf —
a return can be booked up to 3 months ahead) · **out for delivery** (in transit
after it was received) · delivered. Items on the truck when a delivery is cancelled
or rebooked stay *out for delivery* until someone checks them back in on the admin
dashboard (**Back from a delivery — check in**, `JobRepository.checkBackIn`) — never
"in storage" unseen. Nothing leaves a client without a signature: a rebooked or
cancelled pickup's scanned boxes go back to awaiting pickup (or cancelled).

Billable: `inTransit`, `inStorage`, `pendingDelivery`.

---

## Client

| # | Step | Where | What happens |
|---|---|---|---|
| 1 | Discovers StrongBox and browses prices | Website `/`, `/pricing`, `/loose-items` | Quick calculator (boxes + loose items) and full calculator (boxes, loose items, **packing & supplies**, pickup vehicle). No account needed. |
| 2 | "Book Your Pickup" | Website → app `/register?boxes=…&loose=…&vehicle=…&supplies=…&helper=…` | The quote rides along in the link. |
| 3 | Creates an account | App `/register` (or Google on `/login`) | `users` + `clients` docs created; welcome email queued. The quote is restored after sign-up. |
| 4 | Reviews / edits the quote | `/client/order` | Boxes, loose items, **own items by size** (name + L×W×H, priced by volume), supplies (bubble wrap, paper, tape — once-off), packing helper (R/hour, min hours), vehicle (transport = one-way price × 2: collection + return delivery). Running monthly + once-off totals. |
| 5 | Books the pickup | `/client/order/book` | Date (from tomorrow), time window, address, **access notes**, notes. Optional **"Deliver supplies before the pickup"** with its own date (≥ 1 day before pickup) and window — journey **Path A**; otherwise the driver brings supplies on the day — **Path B**. |
| 6 | Sees "Booking received" | Notification + `/client/orders/:jobId` (opened straight after booking) | `bookPickup` creates the pickup (+ supply drop-off for Path A) as **Awaiting confirmation**, one unit per item (`pendingPickup`, rate locked) each with its own QR code. |
| 6a | *(Optional)* Cancels the order | `/client/orders/:jobId` → **Change of plans?** → Cancel pickup | Allowed while the order is awaiting confirmation, confirmed or assigned — until the driver sets off. `cancelOrder` cancels the job (`cancelledBy: client`, optional reason) and its items; a Path A pickup's supply drop-off goes with it, but once the supplies are on their way or delivered the client contacts us instead. Client, admins and any assigned driver are notified. |
| 7 | Prints labels and packs | Order page → Print labels; dashboard **To do** shows "Get N items ready" | A4 sheet, 12 labels; each label's QR opens the item. |
| 7a | Photographs each box while packing | Order page → the item (`/client/orders/:jobId/items/:unitId`) → "Pack & photograph this box" | While the unit is awaiting pickup: take or upload up to 8 photos (**Contents** before sealing, **Sealed box** with its label), remove their own, and note "What's inside?". Photos sit on the unit — the driver sees them on the manifest, ops on the unit, and the client in their inventory afterwards. Read-only once collected. |
| 8 | Gets "Booking confirmed" | Notification | Shows date/window — or "We couldn't confirm" with the reason if declined. |
| 9 | *(Path A)* Receives supplies | At home | Driver arrives with flat-pack boxes, supplies and label sheets; client signs for them. "Your packing supplies are here." |
| 10 | Gets "Driver on the way" | Notification | Includes the **driver's name and E-ID (`DRV-…`)**, also shown on the order (`/client/orders/:jobId`). |
| 11 | Gets "Driver has arrived" | Notification | |
| 12 | Signs the **storage contract** | The driver's phone — or their own: "Sign your storage contract" (push, dashboard To do, order page) → `/client/orders/:jobId/contract` | The contract lists every collected item with its code, size and monthly price, the once-off charges, the first invoice amount and the key terms (`packages/legal`). The client gives their name and signs; on their own phone that goes through `signContract`. The driver then countersigns and the pickup becomes **Collected — in transit**. |
| 12a | Gets the signed contract and the first invoice | Notification + email with the PDFs attached; order page | The contract PDF has both signatures, both names and the date and time of each (SAST). The order page shows the contract and the **Invoice** card (status, Pay now, PDFs). |
| 13 | Gets "Your items are in storage" | Notification | Sent when the driver has scanned every unit in at the facility. |
| 14 | Views inventory | `/client/storage`, `/client/storage/:unitId` | **My Storage lists only what is with us** — in transit, in storage, or booked to come back (the units that are billed). Items still being packed for a pickup, and ones delivered back, are on their orders (Orders keeps the history). Photos, QR, condition, monthly rate, status, activity. **Export inventory (PDF)** lists the same. |
| 15 | Requests a delivery | `/client/requests/new` | Pick in-storage units (partial retrieval is just picking a subset), date tomorrow → 3 months ahead (with what the items still cost until then), window, a saved address or a new one (which they can save), instructions. `requestDelivery` checks ownership/status, moves units to `pendingDelivery`, job **Awaiting confirmation**. The client can cancel it from the order page until the driver starts loading — the units go back to **In storage**. |
| 16 | Gets "Delivery confirmed" → "On the way" (E-ID) → "Arrived" | Notifications | |
| 17 | Receives items, signs | Driver's phone | "Delivery complete — signed for by …" (also emailed). Units `delivered`. |
| 18 | Pays invoices online (Pay now) or by EFT | `/client/subscription` (Billing: latest order, invoices, receipts) | Each invoice is emailed as a PDF; paying sends a receipt PDF (`RCT-…`), also under **Receipts**. The first is issued when they sign for the pickup: a month's storage for each unit collected + **once-off lines** (transport for the collection and return delivery, supplies, helper). Each unit then renews monthly from that day. Delivered units are not renewed. A past-due account can't place new orders. |
| 19 | Books more | `/client/order` | Same flow again. |

## Admin / Ops

| # | Step | Where | What happens |
|---|---|---|---|
| 1 | Sets prices | `/admin/pricing` | The **per-m³ storage rate** (every box and loose item is priced from it by size), boxes (litres), loose items (L×W×H), vehicles, **packing supplies**, **packing helper** (hourly + minimum). Live for the app; website within ~5 min. |
| 2 | Gets "New pickup / delivery to confirm" | Notification · Dashboard **Bookings to confirm** | One card per booking; a Path A pair shows once. Tapping the alert or a dashboard row opens that job's sheet (`/admin/jobs?job=…`). |
| 3 | Reviews and confirms — or declines | `/admin/jobs` → job sheet | Sees address, access notes, items, supplies, helper hours, once-off total, linked supply drop-off. **Confirm**: keep or change date/window, optionally assign driver + fleet vehicle (confirms the linked supply drop-off too). **Decline**: reason shown to the client; booked units are cancelled, delivery units go back to storage. Declining either half of a Path A pair declines both and releases the pickup's units. |
| 4 | Dispatches | Dashboard **Confirmed — needs a driver** → job sheet | Assign / reassign driver and vehicle. The driver's name is saved on the job for the client, and the client's name and phone for the driver (drivers can't read client records). The job sheet lists the booked items and the vehicle size the client chose. Confirmed jobs with no driver — supply drop-offs included — wait on the dashboard. **Cancel** (before start) releases units; cancelling a Path A pickup also cancels its supply drop-off unless that is already under way. |
| 5 | Creates ops jobs directly when needed | `/admin/jobs/new` | 4-step wizard; uses the client's saved address; access notes; already confirmed. |
| 6 | Watches progress | Job sheet | Confirmed, on the way, arrived, collected x/n, photographed, contract sent / signed by the client (when, which phone) / countersigned, in storage x/n, handed over x/n. Once collected: the signed contract PDF and the order's invoice (status, PDFs). Gets "Pickup … signed for — N collected (M not there)". |
| 6a | Moves or rebooks a job | Job sheet → **Change date** (confirmed) · **Rebook for another day** / **Cancel job** (under way) | The client and driver are told the new day. Rebooking clears the visit's check-ins, scans and contract; items on a delivery truck wait under **Back from a delivery — check in** on the dashboard. |
| 7 | Receives at the facility (fallback) | Dashboard **Collected — arriving** → job sheet | Tick units → `inStorage`, when the driver couldn't scan them in. (No bays for now.) |
| 8 | Handles driver issues | `/admin/issues` | Open → in review → resolved (or reopen). |
| 9 | Prints/reprints labels; links blank QR batches | Job sheet · `/admin/qr` | Same code reprinted scans the same. |
| 10 | Bills | Automatic at pickup sign-off, then monthly per unit · client page | Online payments settle themselves ("Payment received" to admins); mark EFT invoices paid or void. Clients go `pastDue` when overdue; admins get a daily count of invoices that went overdue. The client page's job history shows each order's invoice status and contract. |

## Driver

| # | Step | Where | What happens |
|---|---|---|---|
| 1 | Gets "New … assigned" | Notification · `/driver/jobs` | Overdue (unfinished, earlier day), Today, Upcoming. |
| 2 | Opens the job | `/driver/jobs/:jobId` | Client's name, **Navigate** and **Call client**, address, phone, access notes, notes, helper hours, vehicle, supplies checklist ("bring on the day" / "deliver to client"), manifest with the client's packing photos. |
| 3 | **Start** | Bottom button | Pickup / supply drop-off: "Start — I'm on my way" (`inProgress` + `departedAt` → client "on the way"). Delivery: "Start — load at facility". |
| 4 | *(Delivery)* Scan out of storage | Scanner | Each unit `pendingDelivery → inTransit`; then "Loaded — I'm on my way" (needs every unit scanned). |
| 5 | **I've arrived** | Bottom button | `arrivedAt` → client "Driver has arrived". |
| 6 | Scan each unit | Scanner — scan-and-go | A label on the manifest counts the moment it is read (vibration + green banner, "N to go"); no confirm tap. Off-manifest, not-here or already-scanned codes show a red/neutral banner and scanning carries on. "N left" lists what's still to find; the scanner closes back to the job when the step is done. Pickup: `pendingPickup → inTransit`. Delivery: handover scan. |
| 7 | *(Pickup)* **Scan, then photograph** each box | Scanner → camera | Each collect scan opens the camera for **that** box, its code and label shown large ("Photographing SBX-4127-A2 · Books") so the photo is filed against the right one; **Save & scan next** returns to the scanner. Up to 4 photos, **Good / Damaged**; the box goes into `photographedUnitIds`. Scanning a collected box with no photo opens its camera again. Items added at the door (`labelPending`, no label yet) get a **Take photo** button on the manifest instead. Job detail shows "Needs photo" and **Scan to photograph (n left)**; the client can't sign until every collected box has a photo. Deliveries: at least one photo. |
| 8 | **Storage contract** (pickup) | `/driver/signoff/:jobId` | One screen, three steps: (1) go through the contract together; (2) the client signs — **on this phone** (name + pad), or **Send to {client}'s phone** (`contractSentAt`; "Waiting for … to sign" updates live, with "Sign on this phone instead"); (3) the driver countersigns for StrongBox (name + pad, E-ID shown). **Complete sign-off** checks the job afresh (every box scanned and photographed, list unchanged) and writes both signatures and times; pickup → `collected`, and the contract PDF is filed and emailed. Deliveries / supply drop-offs: the client signs only; delivery → `completed`, units `delivered`. |
| 9 | *(Pickup)* **Receive at facility** | Scanner, receive step | Each scan → unit `inStorage`; last unit completes the job. |
| 10 | Reports a problem | Job → "Report a problem with this job" | Linked to the job; includes wrong address / client unavailable. |
| 11 | Shift and E-ID | `/driver/shift` | Start/break/end shift; E-ID card with `DRV-…` for gate access and client verification. |

---

## Where it lives in code

| Concern | File |
|---|---|
| Client packing photos + notes | `app/lib/features/client/providers/client_providers.dart` (`PackingActions`), `PhotoRepository.addUnitPhoto` |
| Booking (pickup + Path A drop-off) | `functions/src/booking.js` (`bookPickup`) |
| Delivery request | `functions/src/delivery.js` (`requestDelivery`) |
| Client cancels an order | `functions/src/orders.js` (`cancelOrder`); rules shown in the app by `canCancelOrder` (`client_orders.dart`) |
| Confirm / decline / dispatch / scans / sign-off / receive | `app/lib/repositories/job_repository.dart` |
| Driver step logic | `app/lib/features/driver/providers/driver_jobs_providers.dart` (`ScanStep`, `scanStepFor`) |
| Notifications per step + priority | `functions/src/messages.js` (`jobCreatedMessages`, `jobUpdatedMessages`, `priorityFor`), `functions/src/reminders.js`; table in `docs/22_NOTIFICATIONS.md` |
| Contract (client signs on their phone) | `functions/src/contract.js` (`signContract`); app `client_contract_screen.dart`, `ContractSummary`, `SignaturePad` |
| Invoice / receipt / contract PDFs + emails | `functions/src/documents.js`, `functions/src/filing.js`, `functions/src/mailer.js` |
| Once-off charges on invoices | `functions/src/billing.js` (`onceOffCharges`) |
| Prices (incl. supplies, helper) | `packages/pricing/pricing.json` → `node packages/pricing/build.mjs` |
| End-to-end tests | `app/test/flows/critical_flows_test.dart`, `functions/test/*.test.js` |

---

## Changing a pickup (added after v5)

A booking is an estimate. The client can add, remove or re-size items on the order page until the
driver arrives; at the door the driver does it with them (including measuring anything that is not
on the price list). The client signs against the final list and its monthly price, and billing
starts from that signature. Details: `docs/20_PICKUPS.md` → Changing a pickup.

## The storage contract (added after v5)

Every pickup is signed as a contract: the collected items and their monthly prices, the once-off
charges and the key terms, signed by the client — on the driver's phone or their own — and
countersigned by the driver. Both signatures, names and times go into the PDF that is filed on the
order and emailed to the client. If the item list changes after the contract was sent or signed,
the signatures are cleared and it is signed again. Details: `docs/20_PICKUPS.md` → Client sign-off.
