# StrongBox Logistics — Claude Code Project Context

This file gives Claude Code persistent context about this project. Read it before making any changes. Then read `docs/25_AI_DEVELOPMENT_RULES.md` — those 37 rules are non-negotiable.

---

## Monorepo Layout

This repo (`ARA-ZET/strongbox`) holds **two apps and shared packages**. Open
`strongbox.code-workspace` in VS Code.

```
strongbox/
├─ app/         Flutter app — everything below in this file refers to app/ unless stated
├─ web/         Next.js marketing site (strongbox.co.za) — separate stack, separate deploy
├─ functions/   Cloud Functions (Node 22): invoices, notifications → push + email, PDFs (invoice, receipt, contract)
├─ packages/
│  ├─ tokens/   design tokens: packages/tokens/tokens.json → app/lib/core/theme/tokens.g.dart + web/lib/tokens.g.ts
│  ├─ pricing/  price list: packages/pricing/pricing.json → app/lib/core/constants/price_list.g.dart + web/lib/pricing.g.ts + functions/src/default-rates.g.json
│  ├─ brand/    logo notes + build.mjs: web/app/icon.svg (site favicon) → Flutter app icons; notification-icon.svg → status-bar icon + web badge
│  ├─ legal/    pickup contract terms: packages/legal/contract_terms.json → app/lib/core/constants/contract_terms.g.dart + functions/src/contract-terms.g.json
│  └─ schema/   shared domain-model contract (not built yet)
├─ docs/        the 25 spec docs — shared
├─ firestore.rules · firebase.json · .firebaserc   at repo root
```

- Paths in this document like `lib/...`, `pubspec.yaml`, `test/...` mean `app/lib/...` etc.
- Run Flutter commands from inside `app/`. Run the token generator from the repo root.
- **Never hardcode a colour, spacing or radius.** Edit `packages/tokens/tokens.json`, run
  `node packages/tokens/build.mjs`, then use `AppColors` / `AppSpacing` / `AppRadius`
  (they delegate to the generated `DesignTokens`). `app/test/core/design_tokens_test.dart` guards drift.
- **One logo everywhere — the website's.** The logo is the site navbar's: filled Material Symbols
  `package_2` + bold "StrongBox". In Flutter use `BrandLogo` / `BrandMark`
  (`lib/core/widgets/brand_logo.dart`) — never another icon. App launcher icons are rasterised from
  the site favicon (`web/app/icon.svg`) by `node packages/brand/build.mjs`. See `packages/brand/README.md`.
- **Never hardcode a price.** Admins set prices in the app at `/admin/pricing`, which writes
  Firestore `priceLists/{tenantId}`. **Storage is priced by volume:** one rate, Rand per m³ per
  month (`measuredItem.price`, default R185, no minimum); every box (`litres`) and loose item
  (standard `lengthCm/widthCm/heightCm`) costs its volume × that rate, rounded up to the Rand
  (`PriceCatalog.repriced()`, worked out on every admin save and stored as each entry's `price`).
  Clients add anything else by name and size (`CustomItem`). Vehicles, packing supplies and the
  packing helper keep fixed prices. One formula in four places — `MeasuredItemPrice` (app),
  `functions/src/volume.js`, `web/lib/volume.ts`, `packages/pricing/build.mjs` — keep them in step. The app reads it via
  `priceCatalogProvider` (live); the site via `getPrices()` in `web/lib/prices.ts` (≤5 min cache).
  `packages/pricing/pricing.json` holds only the defaults used before the first publish —
  run `node packages/pricing/build.mjs` after editing it. `app/test/core/pricing_test.dart` guards drift.
- **The app is for account holders.** Marketing, pricing, calculators and quotes live on the
  website. The app opens on `/login` (or the user's portal when signed in); `/register` stays
  because the site's "Get Started" buttons link to it. Old `/quote` links redirect to `/register`.
- Deployment: `app/` → classic Firebase Hosting via GitHub Action; `web/` → Firebase App Hosting
  (root dir `web`). Both on project `strongbox-app`. See `README.md`.
- **Secrets are gitignored.** `app/lib/core/firebase_options.dart`,
  `app/android/app/google-services.json`, `app/ios/Runner/GoogleService-Info.plist`
  are NOT in git — only their `*.example` twins are. On a fresh clone, copy the
  examples (or run `flutterfire configure`). CI writes `firebase_options.dart`
  from a GitHub secret. Full checklist: `docs/SECURITY.md`. Never re-commit these.

---

## What This App Is

**StrongBox Logistics** is a Flutter web app (responsive: desktop + mobile) for a storage-and-transport business. Clients hand over belongings in boxes. Staff pick them up, store them at a secure facility, and deliver them back on demand — without the client leaving home.

**Billing model (matches the website):** storage is charged per unit per month — each
`StorageUnit` has a `priceKey` (box size, loose item, or `measured` for an item priced by its own
size — `dimensionsCm`, `volumeM3`) and a `monthlyRateZar` recorded when it is registered. Units in `inTransit` / `inStorage` / `pendingDelivery` are billable. Billing is monthly
with no contract, no minimum term and **no term/prepay discounts**. Transport is priced **per trip**
by vehicle: admins enter the per-trip price and the site and app show it as such ("R650/trip",
`VehiclePrice.tripZar`) — never the doubled total. A pickup pays for **both trips** at sign-off
(`PriceList.pickupTransportTrips` = 2 — collection + return delivery; `VehiclePrice.transportZar` is
that total), listed as separate lines on the quote, the booking, the order page and the invoice
(`Job.onceOffLines`, written by `bookPickup`). Deliveries carry no fee. There are no subscription
plans. `StorageBill` does the arithmetic.

**Payments: invoices, paid online (Paystack) or by EFT.** Billing starts when the client signs
for a pickup: `onJobUpdated` invoices the units the driver scanned for their first month, plus the
job's once-off charges. Each unit then renews monthly on the day it was collected (`dailyInvoices`,
unit fields `billingStart` / `billedThrough`) — not on the 1st, no pro-rating; the cycle is an open
decision, see the TODO in `functions/src/billing.js`. Past-due accounts can't place new orders.
Clients tap **Pay now** (`SubscriptionRepository.startPayment` → `createInvoicePayment` → Paystack
checkout); `paystackWebhook` marks the invoice paid once Paystack confirms the charge
(`functions/src/payments.js`). The app never marks its own invoice paid. Or they pay by EFT quoting
the invoice reference and an admin marks it paid or voids it on the client page
(`SubscriptionRepository.markPaid` / `voidInvoice`). `Client.subscriptionStatus`
(`active` / `pastDue`) is written only by the functions. See `functions/README.md`.

**Driver invites:** Fleet → Invite Driver calls the `inviteDriver` function, which creates the
driver's Auth login and `users/{uid}` (`role: driver`, `invited: true`) and emails a
password-setup link. Never create user docs for other people from the client. Existing
accounts are promoted in Settings → Team instead.

**Account closure (POPIA deletion requests):** a client taps Account → Close my account, or an
admin uses ⋮ → Close account… on the client page. It closes 30 days later via the
`requestAccountClosure` / `cancelAccountClosure` / `closeAccountNow` callables and
`dailyClosureSweep` (`functions/src/closure.js`), and only once no items, open orders, unpaid
invoices or unbilled charges remain. Closing deletes the login and clears contact details; name,
email, invoices, order history, photos and signatures are kept admin-only for 5 years, then purged.
Never delete or scrub client data from the app; `clients.closure` is written only by those
functions. See `docs/02_BUSINESS_RULES.md` → Account Closure.

**Notifications:** the app never sends push or email itself. It (or a function) writes a
`notifications` doc; `onNotificationCreated` pushes it via FCM to `users/{uid}.fcmTokens` and
emails opted-in clients through the `mail` collection, which `onMailCreated` sends over SMTP
(secret `SMTP_URL`; see `functions/README.md`). Every step of an order notifies whoever it
affects — the table is in `docs/22_NOTIFICATIONS.md` → Who gets what. Each notification has a
`priority` (`messages.priorityFor()`): **high** ones ("Action needed": contract to sign, driver
arrived, job assigned / moved / cancelled, invoice overdue…) show as `ImportantAlerts` cards atop
the client dashboard, driver Jobs and admin dashboard, an amber inbox row and a red bell badge. A
notification with `emailSeparately: true` is pushed but not emailed — a document email goes
instead. **Pushes land in the phone's notification bar whether the app is open or not** (website
+ Android app): the push itself (`functions/src/push.js`) names the Android channel
(`action_needed` / `updates`, `NotificationChannels`) and the icons; while the app is open,
`PushListener` shows it via `SystemNotificationRepository` (Android: flutter_local_notifications;
web: the push service worker, `web/firebase-messaging-sw.js`, which also handles the tap). The
status-bar icon / web badge come from `packages/brand/notification-icon.svg`. The iOS app isn't
set up for push (Push capability + APNs key).

**Contract and documents:** every pickup is signed as a **storage contract**. Drivers scan each
box and photograph it straight after (`Job.photographedUnitIds`; sign-off needs
`allCollectedPhotographed`). At `/driver/signoff/:jobId` the client signs on the driver's phone,
or on their own after "Send to client's phone" (`contractSentAt` → `/client/orders/:jobId/contract`
→ the `signContract` callable, `functions/src/contract.js`); the driver then countersigns
(`driverSignature*`). `ContractSummary` (`lib/features/contract/widgets/`) is what both see; terms
come from `packages/legal`. Changing the list after it was sent or signed clears the signatures
(`CONTRACT_RESET`, `amend.js`). Functions file PDFs (`functions/src/documents.js` + `filing.js`,
pdfkit) under `{tenantId}/documents/{clientId}/` — the **invoice** when issued
(`onInvoiceCreated` → `pdfPath`), the **receipt** when paid (`receiptPath`, `receiptNumber`
`RCT-…`), the **signed contract** at `collected` (`Job.contractPath`, both signatures, names and
times) — and email each with the PDF attached (the contract always). The app opens them through
`DocumentRepository.link()`; it never writes them. Orders show their invoice's status
(`invoiceStatus()`, `invoiceForOrder()` in `lib/features/billing/utils/invoice_status.dart`);
Billing shows the latest order (`LatestOrderCard`), invoices and receipts.

**The journey (as built):** `docs/journey/JOURNEY.md` has the step-by-step client / admin /
driver flow and the status model; `docs/journey/strongbox-journey-v5.drawio` is the same as a
swimlane diagram. In short: client bookings (`bookPickup`) and delivery requests
(`requestDelivery`) arrive `pendingConfirmation` → admin confirms (or declines) and dispatches →
driver starts, checks in "on my way" / "arrived", scans units (pickup: `pendingPickup →
inTransit`, each photographed after its scan), client signs the contract and the driver
countersigns (pickup job → `collected`) → driver scans units **in at the facility**
(`inStorage`; last one → `completed`). Deliveries: scan out → on my way → arrived →
handover scan → sign → `delivered`. Path A bookings add a linked `supplyDrop` job that brings
empty boxes + packing supplies first. **A booking is an estimate; what the client signs for is what is stored and billed.** Until the
signature a pickup's items can be added, removed or re-sized through the `amendPickup` callable
(`functions/src/amend.js`; app: `PickupAmendments`, `AddPickupItemsDialog` in
`lib/features/orders/`) — the client until the driver arrives, the driver at the door, an admin any
time. Boxes and listed items take the list price; anything else is priced by its size (volume × the
per-m³ rate) — the client gives it when booking (`bookPickup` `custom`) or amending, and the driver
can re-measure any loose item at the door (`amendPickup` `remeasure`, "Re-measure…"). Items a driver adds
at the door count as collected and get their label printed at the facility (`labelPending`). The
sign-off screen shows the final list and monthly price. A booked item that isn't there is marked
**not collected** by the driver (`JobRepository.markNotCollected`, `Job.notCollectedUnitIds`) —
cancelled, never billed. Once-off charges (vehicle + supplies + packing helper,
`Job.onceOffZar`) go on the invoice raised at sign-off. Clients can cancel their own pickup or
delivery until the driver starts it (`cancelOrder`, `functions/src/orders.js`; a Path A pickup takes
its drop-off with it, and can't be cancelled once the supplies are out). Client job writes only go
through these callables; all other job/unit status changes go through `JobRepository`.

Three user roles share one Firebase backend:
- **Admin/Staff** — operations dashboard, inventory, QR management, job dispatch
- **Driver** — daily job list, QR scanning, photo capture, client sign-off
- **Client** — book pickups, photograph boxes while packing, view stored items, request deliveries, see invoices and how to pay

---

## Full Specification Docs (read before building any feature)

All 25 specification documents live at `docs/` in this project folder.

| Doc | Purpose |
|---|---|
| `01_PRODUCT_VISION.md` | What we're building, subscription plans, roadmap |
| `02_BUSINESS_RULES.md` | Non-negotiable business logic |
| `03_DOMAIN_MODEL.md` | All entities and their properties |
| `04_ENUMS.md` | All enums — never use raw strings |
| `05_FIRESTORE_SCHEMA.md` | Exact Firestore structure + indexes |
| `06_FIREBASE_STORAGE.md` | Storage folder structure + security rules |
| `07_FLUTTER_ARCHITECTURE.md` | Repository pattern, freezed, folder structure, pubspec |
| `08_STATE_MANAGEMENT.md` | All providers for every screen |
| `09_REPOSITORIES.md` | All repository interfaces — use these |
| `10_DESIGN_SYSTEM.md` | AppColors, AppSpacing, AppRadius, typography |
| `11_COMPONENT_LIBRARY.md` | All shared widgets — check before building new ones |
| `12_NAVIGATION.md` | All routes, shell setup, deep linking |
| `13_AUTH.md` | Auth screens and flows |
| `14_ONBOARDING.md` | Registration, invites, first-run |
| `15_CLIENT_PORTAL.md` | All client screens, providers, permissions |
| `16_DRIVER_PORTAL.md` | All driver screens, shift, scan, sign-off |
| `17_ADMIN_PORTAL.md` | Admin dashboard, inventory, jobs, fleet |
| `18_QR_SYSTEM.md` | QR generation, linking, scanner widget |
| `19_INVENTORY.md` | Inventory grid, unit detail, add unit |
| `20_PICKUPS.md` | Pickup job lifecycle end-to-end |
| `21_DELIVERIES.md` | Delivery job lifecycle end-to-end |
| `22_NOTIFICATIONS.md` | FCM push, email, in-app bell |
| `23_BILLING.md` | Monthly invoices, online payment (Paystack), EFT, mark paid / void |
| `24_ANALYTICS.md` | Reports, charts, KPI cards |
| `25_AI_DEVELOPMENT_RULES.md` | **READ THIS FIRST** — 37 mandatory rules |
| `26_MINI_MOVES.md` | Mini moves: website (live, enquiry-led), open decisions, phased app plan |

---

## Tech Stack

| Tool | Purpose |
|---|---|
| Flutter (web + mobile) | UI framework |
| Riverpod 2 + riverpod_annotation + riverpod_generator | State management |
| go_router | Navigation / deep linking |
| **freezed + json_serializable** | Immutable data models (mandatory) |
| Firebase Auth | Authentication (email + Google SSO) |
| Cloud Firestore | All app data (real-time) |
| Firebase Storage | Photos (units, items, driver captures, signatures) |
| Cloud Functions (Node.js, `functions/`) | Monthly invoices, Paystack payments, job/billing notifications, push + email fan-out, PDF documents (pdfkit) |
| firebase_messaging | FCM push (web needs `--dart-define=FCM_VAPID_KEY`) |
| flutter_local_notifications | Android: pushes in the notification bar while the app is open (needs compileSdk 37, AGP 9.1+, core library desugaring) |
| qr_flutter | QR code rendering |
| mobile_scanner | Camera-based QR scanning |
| pdf + printing | Printable QR label sheets |
| signature | Client sign-off pad |
| fl_chart | Analytics charts |
| google_fonts | Inter typeface |
| image | Photo compression before upload |

---

## Folder Structure

```
app/
  lib/
  core/
    theme/
      tokens.g.dart          ← GENERATED from packages/tokens/tokens.json — do not edit
      app_colors.dart        ← AppColors — delegates to DesignTokens (USE THESE, never hardcode hex)
      app_spacing.dart       ← AppSpacing — delegates to DesignTokens
      app_radius.dart        ← AppRadius — delegates to DesignTokens
      app_theme.dart         ← ThemeData, component themes
    widgets/                 ← Shared reusable widgets (StatusChip, SummaryCard, etc.)
    constants/
      firestore_collections.dart
    utils/
    exceptions/
      app_exception.dart
  features/
    auth/
      screens/               ← LoginScreen, RegisterScreen
      providers/             ← authStateProvider, currentUserProvider, authNotifierProvider
      models/                ← AppUser (freezed)
    admin/
      screens/               ← Dashboard, Inventory, UnitDetail, QRManagement, Jobs, Fleet, etc.
      providers/
      repositories/          ← implementations of abstract interfaces from core/repositories/
      widgets/               ← AdminShell (sidebar + top bar)
    driver/
      screens/               ← Jobs, JobDetail, Scanner, PhotoCapture, SignOff, Profile, Shift
      providers/
      widgets/               ← DriverShell (bottom nav)
    client/
      screens/               ← Dashboard, MyStorage, UnitDetail, DeliveryRequest, Billing, Account
      providers/
      widgets/               ← ClientShell (top nav desktop / bottom nav mobile)
  repositories/
    abstract/                ← StorageUnitRepository, JobRepository, etc. (interfaces)
    firestore/               ← FirestoreStorageUnitRepository, etc. (implementations)
  routing/
    app_router.dart          ← All routes defined here with role-based redirects
  main.dart
functions/                   ← Cloud Functions: index.js (triggers) + src/ (pure, tested logic)
web/                         ← Next.js marketing site (own stack: React, Tailwind, App Hosting)
packages/
  tokens/                    ← tokens.json + build.mjs (shared design tokens)
  schema/                    ← shared domain-model contract (not built yet)
docs/                        ← 25 spec docs (shared)
```

---

## Architecture: Critical Rules

### Repository Pattern — mandatory
**Never call `FirebaseFirestore.instance` or `FirebaseStorage.instance` from a widget or provider.** Always go through a repository.

```dart
// WRONG — direct Firestore in provider
final unitsProvider = StreamProvider((ref) =>
    FirebaseFirestore.instance.collection('storageUnits').snapshots()...);

// CORRECT — via repository
final unitsProvider = StreamProvider((ref) {
  final repo = ref.watch(storageUnitRepositoryProvider);
  return repo.watchAll(tenantId: Collections.tenantId);
});
```

### freezed Models — mandatory
All domain models use `@freezed`. No plain Dart classes for domain objects.

### tenantId on every query
In v1: `tenantId = 'strongbox-default'` (constant in `Collections`). Every Firestore query must filter by tenantId.

### isDeleted filter on every query
All `watchAll` / `getAll` queries include `where('isDeleted', isEqualTo: false)`.

### Soft delete only
Never call `.delete()` on Firestore documents. Always set `isDeleted: true, deletedAt: serverTimestamp()`.

### Status changes = transaction + AuditEvent
Every status change writes the entity update AND an `AuditEvent` in the same Firestore transaction.

---

## Terminology (Updated)

| Old (avoid) | New (use) |
|---|---|
| `Box` / `BoxModel` | `StorageUnit` |
| `boxes` collection | `storageUnits` collection |
| `boxId` | `unitId` |
| `BoxCard` | `StorageUnitCard` |
| `box_model.dart` | `storage_unit.dart` |

---

## Design System

### Colours — always use AppColors constants, never raw hex

The palette mirrors the marketing site (`web/tailwind.config.ts`). Values live in
`packages/tokens/tokens.json` — when the web palette changes, update both together.

```dart
// lib/core/theme/app_colors.dart
navyDeep       #0A1A33   ← admin sidebar, dark panels, headings (Display/Headline/Title)
navy           #0F2A52   ← dark cards / summary panels
navySoft       #1B3E6F   ← borders + hover on dark grounds
accent         #1D6FE0   ← primary CTA fill, FAB, active fills, progress (ColorScheme.primary)
accentDeep     #1557B5   ← links, emphasis text, selected borders/icons on light grounds
onAccent       #FFFFFF   ← text/icons ON an accent fill (never accentDeep on accent)
sky            #5EA6F5   ← accent for icons/labels on navy or camera backgrounds
skyTint        #E8F1FD   ← chips, icon wells, nav indicator, selected-card fill
scaffold       #F4F8FD   ← page background + input fill (web "mist")
surface        #FFFFFF   ← cards, modals
surfaceContainer #E3ECF7 ← table rows, progress track
textPrimary    #10203A
textSecondary  #4A5A72
textHint       #586A84
border         #C3D2E6
```

Buttons and cards use 12px radius (`AppRadius.md`), inputs 8px (`AppRadius.sm`).
Every button is the site's: 48px, 15px semibold label, 20px icons (phones: 44px, 14px,
18px; use `context.buttonHeight`, never a hard-coded 48); secondary = 1px `borderStrong`
outline. Fields are 52px (phones 48px). Copy is sentence case ("Save changes", not "Save Changes" / "SAVE").
See `docs/10_DESIGN_SYSTEM.md` → Buttons, Page bars.
Shadows are navy-tinted: use `AppShadow.card` / `AppTheme.cardShadow`.

### Status Chip Colours
Each status has a tone (`StatusTone`, `lib/core/theme/status_tone.dart`) — hue *and* icon:
```
not started  pendingPickup / pending / voided                 → grey #F0F0F0, text #4A5A72, clock
waiting      pendingConfirmation / open invoice               → amber #FFF0D4, text #835500, hourglass
booked       scheduled / assigned / confirmed                 → skyTint, text accentDeep, calendar tick
moving now   inProgress / inTransit / pendingDelivery / collected → SOLID accent, white text, truck
done         completed / delivered / inStorage / paid / active → bg #E8F5F0  text #00783F, tick
problem      cancelled / pastDue (overdue) / unpaid / archived → bg #FFEBEB  text #BA1A1A, cross
```
Steps and timelines: done = filled deep blue + tick, current = solid accent + halo + bold
label, upcoming = outlined grey. Notifications: "New" (unread) above "Earlier" (read, greyed).
See `docs/10_DESIGN_SYSTEM.md` → Status Chips.

### Typography — Inter via google_fonts
```
                desktop   phone (<600px)
Display         28 Bold   24 Bold      ← page headlines        (displaySmall)
Headline        22 Bold   18 Bold      ← section / card titles (headlineSmall)
Title           16 Semi   16 Semi      ← card / list titles    (titleMedium)
Label           14 Med    14 Med       ← table headers, chips  (labelLarge)
Body            14 Reg    14 Reg       ← body text             (bodyMedium)
Caption         12 Reg    12 Reg       ← timestamps, hints     (bodySmall)
```
Sizes live in `packages/tokens/tokens.json` (`font.size` / `font.sizeCompact`).
`ResponsiveTheme` (in `MaterialApp.builder`) swaps `AppTheme.light` for `AppTheme.compact`
on phones, so screens just use `textTheme.*` — don't `copyWith(fontSize:)` to shrink for mobile.
All 15 text styles are defined with Inter tracking; never rely on Material's defaults.
To make text heavier use `style.weight(FontWeight.w600)`, never `copyWith(fontWeight:)` — each
Inter weight is its own google_fonts family, so `copyWith` keeps the lighter face.

### Spacing & Shape (AppSpacing / AppRadius constants)
- Card border radius: **12px** (`AppRadius.md`)
- Button border radius: **12px** (`AppRadius.md`); input radius: **8px** (`AppRadius.sm`)
- Status chips: **full pill** (`AppRadius.pill`)
- Card shadow: `AppShadow.card` (blur 20, 4% navyDeep, offset 0,4 — web `shadow-tactile`)
- Page padding: **24px** desktop (`AppSpacing.lg`), **16px** mobile (`AppSpacing.md`)

---

## Shared Widgets (lib/core/widgets/)

Always use these — do not rebuild them inline. See `docs/11_COMPONENT_LIBRARY.md` for full props.

| Widget | Key Props | Notes |
|---|---|---|
| `BrandLogo` / `BrandMark` | `fontSize?` / `size?`, `onDark?` | The StrongBox logo — same as the website navbar |
| `StatusChip` | `status: String` | Auto-selects colour from status string |
| `SummaryCard` | `icon, value, label, trend?` | Dashboard stat cards |
| `AppSearchBar` | `hint, onChanged, onFilter?` | Debounced search bar |
| `PrimaryButton` | `label, onPressed, loading?` | Accent-blue full-width button |
| `SecondaryButton` | `label, onPressed` | Navy outline button |
| `DestructiveButton` | `label, onPressed` | Red button for dangerous actions |
| `StorageUnitCard` | `unit: StorageUnit, onTap` | Inventory grid card with photo |
| `QRDisplayCard` | `qrData, label` | QR image + print/copy actions |
| `PhotoGallery` | `photoUrls, onAddPhoto?` | Scrollable gallery + lightbox |
| `PhotoUploadZone` | `onPhotosSelected, existingPhotos, cameraOnly?` | Dashed upload zone. `cameraOnly: true` = camera, never the gallery (driver screens) |
| `CameraCapture` | `CameraCapture.open(context, title:, allowFiles?)` → `Uint8List?` | In-app camera (live preview, shutter, switch, retake). Use for "Take photo" — `ImagePicker(source: camera)` is only a file input on desktop browsers. Drivers pass `allowFiles: false`: their photos are taken on the spot, never picked |
| `StorageImage` | `url, fit?, width?, height?, error?` | Every Storage photo — on web it falls back to an `<img>` element (no bucket CORS needed). Never use `CachedNetworkImage` / `Image.network` directly for Storage URLs |
| `StepIndicator` | `steps, currentStep` | Multi-step form stepper |
| `SectionHeader` | `title, action?` | Section heading row |
| `LoadingSkeleton` | `.card()`, `.listTile()` | Shimmer loading placeholders |
| `EmptyState` | `icon, title, subtitle, action?` | Empty screen state |
| `AppDataTable` | `columns, rows, onSort` | Sortable data table |
| `PaginationRow` | `currentPage, totalPages, onPageChange` | Table pagination |
| `ConfirmDialog` | `title, message, isDestructive, onConfirm` | Confirmation modal |
| `TableScroll` | `minWidth, child` | Horizontal scroll for tables with `Expanded` cells — never hand-build `SingleChildScrollView` + `ConstrainedBox(minWidth)` (renders nothing) |
| `DialogActions` | `saveLabel, onSave, saving?` | Cancel + save row for custom dialogs — never hand-build a Row of themed buttons (they're full-width and vanish in a Row) |
| `LabelPrintDialog` | `units, preselected?, groupNames?` | Tick boxes/items → print their QR labels (A4, 12/page); `groupNames` groups by client (admin) |
| `printInventory()` | `units, client, business, prices` | `lib/core/utils/inventory_pdf.dart` — client's inventory report PDF |
| `ConnectivityBanner` | — | Offline warning auto-shown |
| `ClosureChecklist` | `blockers, forClient` | What's left before an account can close (from `closureBlockers()`) |
| `StatGrid` | `children, columns, spacing` | Stat / KPI cards in rows sized to their content — never `GridView.count(childAspectRatio:)` for cards (clips on phones) |
| `MobilePage` | `title, child, largeTitle?, leading?, actions?, bottomBar?, fallbackRoute?` | Every client/driver page on phones (<900px): a large title that tucks into the bar on scroll (tab roots), or a slim bar with back / close (`PageLeading`). Turns white with a hairline once content scrolls under it. Back = `pop`, else `go(fallbackRoute)` |
| `PageBottomBar` / `PageBackButton` | `child` / `onPressed, close?` | Pinned call-to-action bar above the home indicator / the back or ✕ button for screens with their own `AppBar` |
| `SegmentedTabs<T>` | `segments: [(value, label)], selected, onChanged` | iOS-style segmented control (Today / Upcoming, Active / Past) — not `SegmentedButton` |
| `AppNavigationBar` | `destinations: [AppNavDestination], selectedIndex, onSelected` | Phone bottom tabs: hairline top, filled selected icon, selection haptic |
| `GroupedSection` / `GroupedTile` | `title?, footer?, children` / `title, icon?, subtitle?, trailing?, onTap?, destructive?` | Settings-style grouped rows (Account screens). Chevron when it opens something; destructive rows red, no chevron |
| `SignaturePad` | `controller, title` | Every signature (driver sign-off, client contract) |

Feature widgets to reuse: `ContractSummary` (`lib/features/contract/widgets/`), `ImportantAlerts`
(`lib/features/notifications/widgets/`, `shownElsewhere` to skip what a screen already shows),
`LatestOrderCard` (`lib/features/client/widgets/`), `InvoiceDocumentButtons` / `openDocument` /
`openInvoicePdf` (`lib/features/billing/widgets/invoice_documents.dart`).

---

## Data Models (all freezed)

### AppUser
```dart
uid, name, email, phone, tenantId
role: UserRole (admin | driver | client)
clientId?, fcmTokens: List<String>, notificationPrefs
isDeleted, deletedAt?
```

### StorageUnit (was BoxModel)
```dart
id, tenantId, clientId
type: UnitType (closed | open)
priceKey?: String (box size / loose-item id from the price list), monthlyRateZar: int
qrCodeId: String (unique SBX-XXXX-XX format)
photoIds: List<String> (Photo doc IDs, not Storage URLs)
label, notes?
status: StorageStatus (pendingPickup|inTransit|inStorage|pendingDelivery|delivered)
warehouseLocationId? (bay, set at receiving), condition?: UnitCondition, receivedAt?
labelPending (added at the door — photographed without a scan, label printed at the facility)
jobId?, createdAt, updatedAt, isDeleted, deletedAt?
```

### Item
```dart
id, tenantId, boxId (= StorageUnit id), clientId, qrCodeId
photoIds: List<String>, description, status, createdAt, isDeleted
```

### Job
```dart
id, tenantId, type: JobType (pickup|delivery|supplyDrop)
clientId, driverId?, driverName?, clientName?, clientPhone? (saved at dispatch for the driver), fleetVehicleId?
status: JobStatus (pendingConfirmation|scheduled|assigned|inProgress|collected|completed|cancelled)
scheduledDate, timeWindow: TimeWindow, address, accessNotes?, notes?
storageUnitIds, scannedUnitIds, notCollectedUnitIds, receivedUnitIds, handedOverUnitIds
supplies: List<SupplyLine>, emptyBoxes, helperHours, suppliesFirst, linkedJobId?
onceOffZar, onceOffLines (invoice lines: each trip, supply, helper), invoicedIn?
confirmedAt?, departedAt?, arrivedAt?, collectedAt?, completedAt?
photoIds, photographedUnitIds (pickup: a photo per scanned box), source? (quote|request)
clientSignatureUrl?, recipientName?, clientSignedAt?, clientSignedOn?: SignedOn (driverPhone|clientPhone)
contractSentAt? (sent to the client's phone), driverSignatureUrl?, driverSignedAt?, driverSignerName?
contractPath? (the signed contract PDF — functions only)
createdAt, updatedAt, isDeleted
```

### Invoice
```dart
id ({clientId}_{YYYY-MM-DD}[_{jobId}]), tenantId, clientId, reference (INV-…), description
amount, currency, status: PaymentStatus (open|paid|voided|uncollectible), lines, charges, dueAt
paidAt?, paidBy? ('paystack' or admin uid), paymentNote?, voidReason?
pdfPath?, receiptNumber? (RCT-…), receiptPath?   ← written by functions only
```

### QRCode
```dart
id, tenantId, code, codeType, isLinked
linkedEntityId?, batchId?, createdAt, linkedAt?, isDeleted
```

---

## Firestore Collections

```
users/{uid}
clients/{clientId}
storageUnits/{unitId}      ← was 'boxes'
items/{itemId}
jobs/{jobId}
qrCodes/{codeId}
qrBatches/{batchId}
auditEvents/{eventId}      ← append-only
vehicles/{vehicleId}       ← fleet cars/bakkies/vans/trucks/trailers (admin write, driver read)
notifications/{notifId}
issueReports/{reportId}
invoices/{clientId}_{YYYY-MM-DD}[_{jobId}] ← issued at pickup sign-off + dailyInvoices; paid by paystackWebhook, or admins mark paid / void
payments/{reference}       ← charges confirmed by Paystack (admin read, functions write)
mail/{id}                  ← outbound email queue; onMailCreated sends + records `delivery` (admin read)
```

---

## Routing (go_router)

```
/login, /register

/admin/dashboard         ← redirect here if role == admin
/admin/inventory
/admin/inventory/:unitId  ← was :boxId
/admin/qr
/admin/jobs
/admin/jobs/new
/admin/jobs/:jobId
/admin/clients
/admin/clients/:clientId    ← closure card + ⋮ → Close account… (directory filters: Closing / Closed accounts)
/admin/fleet
/admin/fleet/:driverId
/admin/reports
/admin/notifications
/admin/issues            ← driver issue reports: open → in review → resolved
/admin/pricing           ← the per-m³ storage rate, boxes (litres), loose items (L×W×H), vehicles, supplies, helper
/admin/settings

/driver/jobs             ← redirect here if role == driver
/driver/jobs/:jobId
/driver/capture           ← ?jobId=&boxId=&afterScan=1 — a box's photo, straight after its scan
/driver/signoff/:jobId    ← pickup: the storage contract (client signs here or on their phone, driver countersigns)
/driver/scan
/driver/shift
/driver/account
/driver/report-issue     ← ?jobId= when reported from a job
/driver/notifications

/client/dashboard        ← redirect here if role == client: To do, stats, active orders, storage by status
/client/storage           ← only what is with us (`isInMyStorage`: inTransit / inStorage / pendingDelivery); ?status=inStorage etc.
/client/storage/:unitId   ← was :boxId; links to the unit's order
/client/orders/:jobId/items/:unitId ← an order's item (awaiting pickup, delivered…); back returns to the order
/client/orders            ← pickups, deliveries, supply drop-offs; ?view=past (old /client/deliveries redirects)
/client/orders/:jobId     ← one order: timeline, items (→ unit), packing progress, driver E-ID, contract, invoice (status, Pay now, PDFs)
/client/orders/:jobId/contract ← the client signs the pickup contract on their phone (pushed; back → the order)
/client/requests/new      ← "Get items back" (request a delivery)
/client/order             ← build a quote (boxes, loose items, own items by size, pickup vehicle) — "New order"
/client/order/book        ← book the pickup for that quote
/client/subscription      ← billing: latest order, invoices (status, PDFs), receipts + how to pay
/client/account
/client/notifications
```

Root `/` redirects based on role. Unauthenticated → `/login`. `/quote` (legacy website link) → `/register`.

**Tabs keep their place.** The client and driver portals are `StatefulShellRoute.indexedStack`s: each
bottom tab is a branch with its own stack (`/client/storage/:unitId` and `/client/orders/:jobId` are
children of their tab, so back returns to the list). Re-tapping the current tab returns to its root.
Pages that cover the tabs (client: notifications, `/client/order`, `/client/order/book`,
`/client/requests/new`; driver: job detail, scan, capture, sign-off, report issue, notifications) are
top-level routes opened with **`context.push`**, and close with `context.canPop() ? pop() : go(fallback)`
so a page opened from a link still has a way out. `GoRouter.optionURLReflectsImperativeAPIs = true`
gives pushed pages a URL and a browser-history entry. In tests read the top page with
`router.state.uri.path` — a push doesn't change `routerDelegate.currentConfiguration`.

---

## Shell Layouts

### Admin Shell
- **Desktop (>900px):** Fixed 240px navy sidebar + scrollable main content
- **Mobile:** Bottom NavigationBar (5 tabs) + Drawer for overflow items
- Sidebar nav items: Dashboard, Inventory, Job Tracking, Fleet, Clients, Reports, Settings, Support
- Bottom of sidebar: accent "Quick Scan" button, then Settings, Support, Logout

### Driver Shell
- **Mobile-first** (all driver screens are mobile-sized)
- Bottom `AppNavigationBar`: Jobs, Scan (pushes `/driver/scan`, not a tab), Shift (only while a shift is open), Account
- No shell app bar: each tab draws its own `MobilePage` header (bell = `DriverNotificationBell`)

### Client Shell
- **Desktop:** Top nav bar — Logo + Home, My Storage, Orders, Billing + "New order" menu (Store more
  items / Get items back) + notification bell + avatar
- **Mobile:** Bottom `AppNavigationBar`: Home, My Storage, Orders, Billing, Account. No shell app bar or
  logo: each page draws its own `MobilePage` header with `ClientHeaderActions.all` ("New order" bottom
  sheet + `NotificationBell`). Pages over the tabs (`ClientShell(child:)`) are full-screen
- "Store more items" / "Get items back" always go through `openStoreMore` / `openGetItemsBack`
  (`new_order_button.dart`) so they push and close back to where the client was
- Order wording, timeline steps and dashboard to-dos are pure functions in
  `lib/features/client/utils/client_orders.dart` (tested) — reuse them, don't re-word statuses in widgets

---

## Designs Reference

All screen designs are PNG images at:
```
/Users/Bunny/Documents/stitch_strongbox_ui_logistics_kit/{screen_name}/screen.png
```

Screen index:
```
Admin:   admin_portal_dashboard, admin_clients_list, admin_client_detail,
         admin_all_inventory, admin_box_detail, admin_qr_management,
         admin_jobs_list, admin_create_new_job_step_1/_2/_3_schedule/_4_confirm,
         admin_drivers_fleet, admin_driver_detail_view,
         admin_notifications_alerts_center, admin_reports_analytics_dashboard

Driver:  driver_portal_jobs, driver_job_detail, driver_qr_scanner,
         driver_photo_capture, driver_client_sign_off, driver_profile_stats,
         driver_shift_management_id, driver_report_issue_maintenance

Client:  client_portal_home, client_portal_dashboard_overview,
         client_portal_my_storage, client_box_detail_view,
         client_request_delivery_step_1, client_subscription_billing,
         client_account_settings, client_team_notification_settings

Auth:    strongbox_login, strongbox_login_mobile, strongbox_registration_payment
```

Always read the PNG first with the Read tool before implementing any screen.

---

## Key Patterns

### Riverpod
- Use `@riverpod` annotation + `riverpod_generator` for all providers
- Real-time Firestore data → `StreamProvider`
- One-time reads → `FutureProvider`
- Mutable state (forms, filters) → `Notifier` / `AsyncNotifier`
- Action notifiers (`build() {}` + async write methods, called via `.notifier`) → **`@Riverpod(keepAlive: true)`**.
  Screens don't watch them, so auto-dispose tears them down mid-write and the success
  lands as "Bad state: Future already completed" though the write went through.
- Never call Firestore directly from widgets — always go through a repository

### Responsive Layout
```dart
LayoutBuilder(builder: (context, constraints) {
  if (constraints.maxWidth > 900) return DesktopLayout();
  return MobileLayout();
})
```
For phone-only tweaks (not layout switches) use `lib/core/theme/responsive.dart`:
`context.isCompact` (< 600px) and `context.cardPadding` (16 on phones, 24 otherwise) —
use it for card/panel padding instead of a fixed `AppSpacing.lg`. Bottom-nav labels must fit
one line at ~78px (5 tabs on a phone): give long ones a short mobile label.

### Firestore Writes — always server timestamps
```dart
'createdAt': FieldValue.serverTimestamp(),
'updatedAt': FieldValue.serverTimestamp(),
```

### QR Code Formats
- Storage unit: `SBX-{4digits}-{letter}{digit}` e.g. `SBX-9942-A1`
- A label's QR holds a link, `qrPayload(code)` → `https://app.strongbox.co.za/s/SBX-9942-A1`, so a
  normal phone camera opens the item; scanners must read codes with `codeFromScan(raw)`
- Item: `ITM-{4digits}-{letter}{digit}` e.g. `ITM-1234-B2`
- Driver E-ID: `staffRef(uid)` → `DRV-Q2N7HC` (never derived visibly from the uid)
- Booked pickups: `bookPickup` gives every unit its own `SBX-` code at booking; clients print
  labels from My Storage, drivers can print them from the job, and scan them at collection

### Photo Storage Paths
```
{tenantId}/storageUnits/{unitId}/exterior/{timestamp}-{8charUUID}.jpg
{tenantId}/storageUnits/{unitId}/client/{timestamp}.jpg   ← client packing photos (pendingPickup only)
{tenantId}/jobs/{jobId}/driver-photos/{timestamp}-{8charUUID}.jpg
{tenantId}/jobs/{jobId}/signature.png          ← client, signed on the driver's phone
{tenantId}/jobs/{jobId}/client-signature.png   ← client, signed on their own phone (signContract)
{tenantId}/jobs/{jobId}/driver-signature.png   ← the driver's countersignature
{tenantId}/drivers/{uid}/profile.jpg
{tenantId}/documents/{clientId}/invoices|receipts|contracts/{id}.pdf  ← functions write; the client + admins read
```

---

## Build Stages

See `strongbox_claude_code_prompts.md` for the full prompt for each stage. **All seven stages are built.**

| Stage | Content | Status |
|---|---|---|
| 1 | Project setup, design system, shared widgets, auth screens | Done |
| 2 | Admin shell, dashboard, client directory, client detail | Done |
| 3 | Inventory grid, unit detail, QR batch + linking | Done |
| 4 | Jobs list, 4-step job creation, fleet, notifications, reports | Done |
| 5 | Driver portal — all screens | Done |
| 6 | Architecture audit + client portal — all screens | Done |
| 7 | Billing (invoices + EFT), Cloud Functions, FCM, deployment | Done |

---

## Do Not

- Do not hardcode hex colours — always use `AppColors.*`
- Do not hardcode spacing — always use `AppSpacing.*`
- Do not put business logic in widgets — use providers
- Do not call `FirebaseFirestore` or `FirebaseStorage` directly from UI or providers
- Do not use plain Dart classes for domain models — use `@freezed`
- Do not use raw strings for statuses — use enums
- Do not call `.delete()` on Firestore documents — use soft delete
- Do not write two Firestore documents in separate `.set()` calls — use transactions
- Do not create new shared widgets without checking `lib/core/widgets/` first
- Do not use `setState` for anything that spans multiple screens
- Do not skip reading the screen PNG before implementing a screen
- Do not query Firestore without filtering `tenantId` and `isDeleted == false`
- Do not loosen `firestore.rules` / `storage.rules` to make a write pass: drivers may only move
  units on their own job, in order (`driverStep`); clients read only their own photos; audit events
  carry the writer's own uid. Add a rules test in `functions/test-emulator/backend.test.js` instead.
- Do not act on a job from the copy on screen — re-read its status inside the transaction
  (`_freshStatus` in `job_repository.dart`)
- Do not show Firebase ids (uids, client / job / unit / invoice ids) on screen, in labels or
  documents — use `clientRef` / `jobRef` / `staffRef` (`lib/core/utils/public_ref.dart`,
  mirrored in `functions/src/references.js`). Ids in route URLs are fine.
