/**
 * Storage priced by volume: Rand per cubic metre per month, rounded up to the
 * Rand, no minimum. The same sum as the app (`MeasuredItemPrice`), the
 * booking function (functions/src/volume.js) and packages/pricing/build.mjs —
 * so what a visitor sees here is what the booking charges.
 */

/** Longest side accepted, in cm. */
export const MAX_SIDE_CM = 500;
/** Longest name an own item can have (the quote URL carries it). */
export const MAX_LABEL = 40;
/** Own items one quote can carry. */
export const MAX_CUSTOM = 20;

/** m³ of l × w × h cm, to 2 decimals and at least 0.01. */
export function volumeM3(l: number, w: number, h: number): number {
  return Math.max(1, Math.round((l * w * h) / 10000)) / 100;
}

/** Monthly price of `m3` cubic metres at `perM3` Rand, rounded up. */
export function monthlyFor(m3: number, perM3: number): number {
  return Math.max(0, Math.ceil(m3 * perM3 - 1e-9));
}

export const validSide = (cm: number) =>
  Number.isInteger(cm) && cm >= 1 && cm <= MAX_SIDE_CM;

/** A name the quote URL can carry: no `,` or `:`, single spaces, ≤ 40 chars. */
export function cleanLabel(raw: string): string {
  return raw.replace(/[,:]/g, " ").replace(/\s+/g, " ").trim().slice(0, MAX_LABEL).trim();
}

/** "188 × 152 × 60 cm". */
export const sizeLabel = (l: number, w: number, h: number) => `${l} × ${w} × ${h} cm`;
