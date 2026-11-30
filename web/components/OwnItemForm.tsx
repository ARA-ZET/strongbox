"use client";

import { useId, useState } from "react";
import type { CustomItem } from "@/lib/quote";
import { cleanLabel, MAX_LABEL, MAX_SIDE_CM, monthlyFor, validSide, volumeM3 } from "@/lib/volume";

/**
 * Add something that isn't on the list: a name and its length × width ×
 * height in cm, priced by volume as the visitor types — the same sum the
 * booking charges (lib/volume.ts). The driver checks the size at pickup.
 */
export default function OwnItemForm({
  perM3,
  onAdd,
  onClose,
}: {
  perM3: number;
  onAdd: (item: CustomItem) => void;
  onClose: () => void;
}) {
  const id = useId();
  const [name, setName] = useState("");
  const [sides, setSides] = useState({ length: "", width: "", height: "" });

  const numbers = [sides.length, sides.width, sides.height].map((s) => Number(s));
  const sized = numbers.every(validSide);
  const label = cleanLabel(name);
  const volume = sized ? volumeM3(numbers[0], numbers[1], numbers[2]) : null;
  const ready = sized && label.length > 0;

  const add = () => {
    if (!ready) return;
    onAdd({
      label,
      lengthCm: numbers[0],
      widthCm: numbers[1],
      heightCm: numbers[2],
      quantity: 1,
    });
    setName("");
    setSides({ length: "", width: "", height: "" });
  };

  const input =
    "w-full h-11 px-3 rounded-lg border border-navy-deep/15 bg-surface-white text-navy-deep focus:border-accent-deep focus:outline-none";

  return (
    <form
      className="p-4 border-2 border-accent-deep/40 rounded-xl bg-mist space-y-3"
      onSubmit={(e) => {
        e.preventDefault();
        add();
      }}
    >
      <div className="flex justify-between items-center">
        <p className="font-body-strong text-navy-deep text-sm">Add your own item</p>
        <button
          type="button"
          onClick={onClose}
          className="text-sm font-body-strong text-accent-deep hover:underline"
        >
          Done
        </button>
      </div>
      <p className="text-xs text-on-surface-variant">
        Not on our list? Give its size and we charge by the space it takes: R{perM3} per m³ a
        month. Your driver checks the size at pickup.
      </p>
      <div>
        <label htmlFor={`${id}-name`} className="block text-xs font-body-strong text-navy-deep mb-1">
          What is it?
        </label>
        <input
          id={`${id}-name`}
          className={input}
          value={name}
          maxLength={MAX_LABEL}
          placeholder="e.g. Piano, garden bench"
          onChange={(e) => setName(e.target.value)}
        />
      </div>
      <div className="grid grid-cols-3 gap-2">
        {(["length", "width", "height"] as const).map((side) => (
          <div key={side}>
            <label
              htmlFor={`${id}-${side}`}
              className="block text-xs font-body-strong text-navy-deep mb-1 capitalize"
            >
              {side} (cm)
            </label>
            <input
              id={`${id}-${side}`}
              className={`${input} tabular-nums`}
              inputMode="numeric"
              pattern="[0-9]*"
              maxLength={3}
              value={sides[side]}
              onChange={(e) =>
                setSides((prev) => ({ ...prev, [side]: e.target.value.replace(/\D/g, "") }))
              }
            />
          </div>
        ))}
      </div>
      <div className="flex items-center justify-between gap-3">
        <p aria-live="polite" className="text-sm text-navy-deep">
          {volume === null ? (
            <span className="text-on-surface-variant text-xs">
              Measure the longest, widest and tallest points (1–{MAX_SIDE_CM} cm).
            </span>
          ) : (
            <span className="font-body-strong tabular-nums">
              {volume.toFixed(2)} m³ · R{monthlyFor(volume, perM3)}/mo
            </span>
          )}
        </p>
        <button
          type="submit"
          disabled={!ready}
          className="shrink-0 h-11 px-4 rounded-lg bg-accent text-on-accent font-body-strong text-sm disabled:opacity-40 hover:opacity-90 transition-opacity"
        >
          Add item
        </button>
      </div>
    </form>
  );
}
