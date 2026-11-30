/**
 * Storage priced by volume: Rand per cubic metre per month
 * (`measuredItem.price` in priceLists/{tenantId}), rounded up to the Rand,
 * with no minimum.
 *
 * The same sum runs in packages/pricing/build.mjs (the default list), the
 * app (`MeasuredItemPrice`) and the website (web/lib/volume.ts). Listed
 * boxes and items carry their worked-out `price` in the price list; this
 * module prices the client's own items (booking) and the ones the driver
 * adds or re-measures at the door (amend).
 */
const { HttpsError } = require("firebase-functions/v2/https");

/** Sides are whole centimetres, 1–500. */
const MIN_SIDE_CM = 1;
const MAX_SIDE_CM = 500;
const MAX_LABEL = 60;
/** The priceKey units priced by size are stored under. */
const SIZED_KEY = "measured";

function bad(message) {
  return new HttpsError("invalid-argument", message);
}

/**
 * Volume of [l] × [w] × [h] cm in m³, to 2 decimals and at least 0.01.
 * @return {number}
 */
function volumeM3(l, w, h) {
  return Math.max(1, Math.round(l * w * h / 10000)) / 100;
}

/**
 * Monthly price of [m3] cubic metres at [perM3Zar], rounded up to the Rand.
 * @return {number}
 */
function monthlyFor(m3, perM3Zar) {
  return Math.max(0, Math.ceil(m3 * perM3Zar - 1e-9));
}

/**
 * Monthly price of an item measuring [l] × [w] × [h] cm. Pure.
 * @param {{perM3Zar: number}} rate
 * @return {{volumeM3: number, monthlyZar: number}}
 */
function measuredPrice(l, w, h, rate) {
  const volume = volumeM3(l, w, h);
  return { volumeM3: volume, monthlyZar: monthlyFor(volume, rate.perM3Zar) };
}

/**
 * The per-m³ rate, if items may be priced by size right now.
 * @param {object} catalog from catalogFrom()
 * @return {{perM3Zar: number}}
 * @throws {HttpsError}
 */
function sizedRate(catalog) {
  const rate = catalog.measuredItem || { active: false };
  if (rate.active === false || !(rate.perM3Zar > 0)) {
    throw bad("Items that aren't on the price list can't be added " +
      "right now.");
  }
  return rate;
}

/**
 * A trimmed item name, or throws.
 * @return {string}
 */
function sizedLabel(raw) {
  const label = String((raw && raw.label) || "").trim().slice(0, MAX_LABEL);
  if (!label) throw bad("Say what the item is.");
  return label;
}

/**
 * The sides of [raw] ({lengthCm, widthCm, heightCm}), validated.
 * @return {number[]} [length, width, height]
 */
function sizedSides(raw, label) {
  return ["lengthCm", "widthCm", "heightCm"].map((key) => {
    const value = Number(raw && raw[key]);
    if (!Number.isInteger(value) || value < MIN_SIDE_CM ||
        value > MAX_SIDE_CM) {
      throw bad(`Give the size of "${label}" in whole centimetres, up to ` +
        `${MAX_SIDE_CM} a side.`);
    }
    return value;
  });
}

/**
 * Storage-unit fields for [name] measuring [sides], priced at [rate]: the
 * shape bookings and amendments write.
 * @param {string} name
 * @param {number[]} sides [length, width, height] in cm
 * @param {{perM3Zar: number}} rate
 */
function sizedUnit(name, sides, rate) {
  const price = measuredPrice(...sides, rate);
  return {
    priceKey: SIZED_KEY,
    monthlyRateZar: price.monthlyZar,
    type: "open",
    label: `${name} (${price.volumeM3.toFixed(2)} m³)`,
    volumeM3: price.volumeM3,
    dimensionsCm: { length: sides[0], width: sides[1], height: sides[2] },
  };
}

/**
 * [unit]'s name without the " (1.44 m³)" a sized label ends with.
 * @param {{label?: string}} unit
 * @return {string}
 */
function baseLabel(unit) {
  return String((unit && unit.label) || "Item")
      .replace(/ \(\d+(\.\d+)? m³\)$/, "");
}

module.exports = {
  MAX_SIDE_CM,
  SIZED_KEY,
  volumeM3,
  monthlyFor,
  measuredPrice,
  sizedRate,
  sizedLabel,
  sizedSides,
  sizedUnit,
  baseLabel,
};
