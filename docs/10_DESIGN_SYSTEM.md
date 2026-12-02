# 10 — Design System

Source of truth for all visual decisions. Always use these constants — never hardcode values.

---

## Colours (`lib/core/theme/app_colors.dart`)

```dart
class AppColors {
  // Brand
  static const navy      = Color(0xFF1A2B4A);  // Sidebar, dark buttons, headings
  static const amber     = Color(0xFFFEAE2C);  // Primary CTA, active nav, highlights
  static const amberDark = Color(0xFF6B4500);  // Text ON amber buttons

  // Backgrounds
  static const scaffold         = Color(0xFFF5F2FF);  // Page background
  static const surface          = Color(0xFFFFFFFF);  // Cards, modals
  static const surfaceContainer = Color(0xFFEFECFF);  // Table rows, input bg

  // Text
  static const textPrimary   = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF44474E);
  static const textHint      = Color(0xFF586A84);

  // Border
  static const border = Color(0xFFC5C6CF);

  // Status — background colours (for chips and banners)
  static const statusSuccessBg = Color(0xFFE8F5F0);
  static const statusWarningBg = Color(0xFFFFF3E0);
  static const statusErrorBg   = Color(0xFFFFEBEB);
  static const statusPendingBg = Color(0xFFF0F0F0);
  static const statusPastDueBg = Color(0xFFFFF0D4);

  // Status — text/icon colours
  static const statusSuccess = Color(0xFF00783F);
  static const statusWarning = Color(0xFFAD4A00);
  static const statusError   = Color(0xFFBA1A1A);
  static const statusPending = Color(0xFF67696F);
  static const statusPastDue = Color(0xFF835500);

  // Overlays
  static const overlay     = Color(0x80000000);  // 50% black overlay
  static const cardShadow  = Color(0x14000000);  // 8% black shadow
}
```

---

## Typography

Font: **Inter** via `google_fonts`. Load once in `app_theme.dart`.

| Style name | Size (desktop) | Size (phone, <600px) | Weight | Use |
|---|---|---|---|---|
| display | 28px | 24px | Bold (700) | Page headlines (`displaySmall`) |
| headline | 22px | 18px | Bold (700) | Section / card titles (`headlineSmall`) |
| title | 16px | 16px | SemiBold (600) | Card and list titles (`titleMedium`) |
| label | 14px | 14px | Medium (500) | Table headers, chips, field labels (`labelLarge`) |
| button | 15px | 14px | SemiBold (600) | Every button label — filled, outlined, text (token `font.size.button`) |
| bar | 17px | 17px | SemiBold (600) | Slim page-bar titles: `MobilePage` and every `AppBar` (token `font.size.bar`) |
| body | 14px | 14px | Regular (400) | Table rows, body text (`bodyMedium`) |
| caption | 12px | 12px | Regular (400) | Timestamps, hints (`bodySmall`) |
| overline | 11px | 11px | Medium (500) | ALL CAPS labels (`labelSmall`) |

Phone sizes come from `font.sizeCompact` in `packages/tokens/tokens.json`; `ResponsiveTheme`
applies them below 600px. Tracking: 0 for text sizes, slightly negative for display and
headline (Inter). All 15 Material text styles are defined — none fall back to Material's
larger, wider-tracked defaults.

**Changing weight:** use `style.weight(FontWeight.w600)` (`TextStyleWeight` in `app_theme.dart`),
not `copyWith(fontWeight:)`. google_fonts registers each Inter weight as its own family
(`Inter_regular`, `Inter_700`…), so `copyWith` keeps the base face and a heavier weight does
not render; `.weight()` swaps in the matching face.

Figures are proportional: Inter's tabular "1" leaves gaps in static values ("R 1 5 1"). Opt in
with `FontFeature.tabularFigures()` only for numbers that tick (the shift timer) or line up in
columns.

**Copy is sentence case** — buttons, headings, field labels, page titles: "Save changes",
"Create account", "Email address". ALL CAPS only for small overline section labels
("PERSONAL DETAILS"), never for buttons or chips.

**Copy is short and plain.** Most people read it on a phone, so:

- Helper text and hints: one or two short sentences, about 90 characters at most. Say what
  happens next or what to do, not how the system works.
- Don't repeat what the screen already shows (a button, a link, a price next to it).
- Keep every fact a person acts on: when they are billed, what can't be undone, what they
  must do. Cut the rest.
- Plain words over formal ones: "Link them to keep tracking", not "Please assign them to
  maintain tracking integrity".
- Closure, privacy and contract wording carries legal promises. Shorten it only if every
  promise stays (see `docs/05` and `web/app/privacy`).

```dart
// Usage
Text('Page Title', style: Theme.of(context).textTheme.displayLarge)
// Or directly:
GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.textPrimary)
```

---

## Spacing

Use multiples of 4. Define as constants:

```dart
class AppSpacing {
  static const xs  = 4.0;
  static const sm  = 8.0;
  static const md  = 16.0;
  static const lg  = 24.0;
  static const xl  = 32.0;
  static const xxl = 48.0;
}
```

- **Page padding:** 24px desktop, 16px mobile
- **Card padding:** 16px
- **Section gap:** 24px between major sections
- **Item gap:** 12px between list/grid items

---

## Border Radius

```dart
class AppRadius {
  static const sm   = BorderRadius.all(Radius.circular(8));   // Inputs, buttons
  static const md   = BorderRadius.all(Radius.circular(12));  // Cards, modals
  static const lg   = BorderRadius.all(Radius.circular(16));  // Large panels
  static const pill = BorderRadius.all(Radius.circular(999)); // Status chips
}
```

---

## Elevation / Shadow

```dart
class AppShadow {
  static const card = [
    BoxShadow(blurRadius: 8, color: AppColors.cardShadow, offset: Offset(0, 2)),
  ];
  static const modal = [
    BoxShadow(blurRadius: 24, color: AppColors.cardShadow, offset: Offset(0, 8)),
  ];
}
```

---

## Buttons

One spec for every button. On tablets and desktops it matches the site's
`web/components/ui/Button.tsx`; on phones (< 600px) it is the size of the buttons in the apps
people already use. It lives in `AppTheme` (button themes), so screens use plain
`ElevatedButton` / `OutlinedButton` / `TextButton` and only override what differs. For an
inline button use `minimumSize: Size(0, context.buttonHeight)` (Elevated and Outlined are
full-width by default); never hard-code 48. Phones still get a 48px tap area
(`MaterialTapTargetSize.padded`).

| | Primary (`ElevatedButton`, `PrimaryButton`) | Secondary (`OutlinedButton`, `SecondaryButton`) | Text (`TextButton`) |
|---|---|---|---|
| Fill | `AppColors.accent` | none | none |
| Label | `onAccent`, 15px SemiBold (phone 14px) | `navyDeep`, 15px SemiBold (phone 14px) | `accentDeep`, 15px SemiBold (phone 14px) |
| Border | — | 1px `borderStrong` (navy-deep 25%); `navyDeep` when pressed/hovered | — |
| Height | 48px (phone 44px) | 48px (phone 44px) | 40px |
| Padding | 20px sides (phone 16px) | 20px sides (phone 16px) | Material default |
| Radius | 12px (`AppRadius.md`) | 12px | — |
| Icon | 20px (phone 18px), 8px gap | 20px (phone 18px), 8px gap | 20px (phone 18px) |

- Destructive: `DestructiveButton` (red fill, white label), same size.
- A text button that starts a column (an "Add items" link under a list) takes
  `TextButton.styleFrom(padding: EdgeInsets.zero)` so its icon lines up with the content
  above, not 12px in.
- A text button in a card's title row is compact (`shrinkWrap` + `VisualDensity.compact`,
  no padding) so the title sits where it does on cards without one.

## Page bars

`MobilePage` and `AppBarTheme` share one look, so pages with their own `AppBar` (driver job,
sign-off, report issue) line up with the rest: 52px tall, a 48px back / close button with the
title straight after it, 17px SemiBold `navyDeep`, mist (`scaffold`) at rest and white once
content scrolls under it.

A portal's home tabs (client: Home, My Storage, Orders, Billing, Account) pass
`showBrand: true`: the bar shows the StrongBox logo and name on the left, the page's actions
on the right, and the large page title below. Admin phones get the same bar from `AdminShell`.

**Tables on phones.** A table whose columns don't fit a phone becomes a list below 600px
(`context.isCompact`): one row per record, with what people scan for first. The admin jobs
list and the dashboard's "Today's jobs" use `JobListTile`, which shows the client and status,
then the type, reference and when, then the driver.

### FAB (floating action)
- Background: `AppColors.amber`
- Icon: white
- Size: 56px circle

---

## Inputs

```dart
InputDecoration(
  filled: true,
  fillColor: AppColors.surfaceContainer,
  border: OutlineInputBorder(
    borderRadius: AppRadius.sm,
    borderSide: BorderSide(color: AppColors.border),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: AppRadius.sm,
    borderSide: BorderSide(color: AppColors.navy, width: 1.5),
  ),
  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
)
```

---

## Status Chips

Always use the `StatusChip` widget. Every status belongs to one **tone** (`StatusTone`,
`lib/core/theme/status_tone.dart`) with its own hue *and* icon, so no two stages look alike and
colour is never the only cue. Enum `chipBgColour` / `chipTextColour` read the same tones.

| Tone | Status strings | Look | Icon |
|---|---|---|---|
| neutral — not started | `pendingPickup`, `pending`, `voided`, anything unlisted | grey `#F0F0F0`, text `textSecondary`, `border` outline | clock |
| waiting — on someone | `pendingConfirmation`, `open` (unpaid invoice), `maintenance` | amber `statusPastDueBg`, text `statusPastDue` | hourglass |
| booked — confirmed | `scheduled`, `assigned`, `confirmed`, `trialing` | `skyTint`, text `accentDeep` | calendar tick |
| active — moving now | `inProgress`, `inTransit`, `pendingDelivery`, `collected`, `onJob` | **solid** `accent`, white text — the only filled chip | truck |
| done | `completed`, `delivered`, `inStorage`, `paid`, `active`, `available` | `statusSuccessBg`, text `statusSuccess` | tick |
| problem | `cancelled`, `pastDue` (overdue), `unpaid` (written off), `archived`, `outOfService`, `critical` | `statusErrorBg`, text `statusError` | cross / ! |

Pale tones get a 1px outline in their own colour (≈30%) so they have an edge on white cards.
The orange `statusWarning` pair is not a chip colour: it sat too close to amber.
Chip shape: full pill. Padding: 3px vertical, 8–10px horizontal. Icon 14px. Font: 12px SemiBold.

### Steps and timelines

Done, current and upcoming must never look alike — not by colour alone:

- **Done:** filled `accentDeep` circle with a tick; label `textSecondary`.
- **Current / now:** filled `accent` circle with a `skyTint` halo (4px spread); label bold
  `textPrimary` (order timeline: time in `accentDeep`).
- **Up next** (order timeline): `accentDeep` ring with a centre dot, "Up next".
- **Upcoming:** white circle, 2px `border` outline; label `textHint`.

`StepIndicator`, the order Progress card and the item Journey card all follow this.

### Seen and unseen

Notification lists group **New** (unread; action-needed first) above **Earlier** (read). Unread:
tinted row, semibold dark title, blue time, 10px dot. Read: white row, regular `textSecondary`
title, `textHint` body, greyed icon.

---

## Admin Sidebar

- Width: 240px (fixed on desktop)
- Background: `AppColors.navy`
- Nav item height: 48px
- Nav item padding: 12px horizontal
- Nav item border radius: 8px
- Active state: background `AppColors.amber`, icon + text `AppColors.amberDark`
- Inactive state: icon + text white at 70% opacity

---

## Cards

```dart
Card(
  color: AppColors.surface,
  shape: RoundedRectangleBorder(borderRadius: AppRadius.md),
  elevation: 0,
  child: DecoratedBox(
    decoration: BoxDecoration(
      boxShadow: AppShadow.card,
      borderRadius: AppRadius.md,
    ),
    child: Padding(padding: EdgeInsets.all(AppSpacing.md), child: ...),
  ),
)
```

---

## Tables

- Header row: background `AppColors.surfaceContainer`, text `AppColors.textSecondary`, 12px Medium ALL CAPS
- Data rows: white background, 12px border-bottom with `AppColors.border`
- Row hover (desktop): background `AppColors.surfaceContainer`
- Row height: 56px minimum
- Cell padding: 12px horizontal

---

## Empty States

Consistent empty state pattern:
- Centre-aligned container
- Illustration or icon (64px, grey)
- Heading (16px SemiBold, navy)
- Subtext (14px, grey)
- Optional primary action button

---

## Animations

- Page transitions: `FadeTransition` 200ms
- List item add/remove: `AnimatedList` with slide + fade 300ms
- Status chip colour change: `AnimatedContainer` 200ms
- Loading skeleton: shimmer animation using `shimmer` package (amber → light grey)
- Scanner viewfinder: pulsing border animation 1.5s loop
