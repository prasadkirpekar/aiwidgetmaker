import { formatRuntimeNumber } from "./evaluate";
import type { StateValue } from "./types";

const MONTHS = [
  "Jan",
  "Feb",
  "Mar",
  "Apr",
  "May",
  "Jun",
  "Jul",
  "Aug",
  "Sep",
  "Oct",
  "Nov",
  "Dec",
];

const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:\d{2})?)?$/;

function isChecklist(v: StateValue): v is Array<{ label: string; done: boolean }> {
  return (
    Array.isArray(v) &&
    v.every(
      (item) =>
        typeof item === "object" &&
        item !== null &&
        "label" in item &&
        "done" in item
    )
  );
}

function formatDateValue(raw: string): string {
  const ms = Date.parse(raw);
  if (!Number.isFinite(ms)) return raw;
  const d = new Date(ms);
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}`;
}

export function formatValueForDisplay(
  value: StateValue | undefined,
  declaredType?: string
): string {
  if (value === undefined || value === null) return "—";
  if (typeof value === "number") return formatRuntimeNumber(value);
  if (typeof value === "boolean") return value ? "On" : "Off";
  if (typeof value === "string") {
    if (declaredType === "date" || ISO_DATE_RE.test(value)) {
      return formatDateValue(value);
    }
    return value;
  }
  if (isChecklist(value)) {
    const done = value.filter((i) => i.done).length;
    return `${done}/${value.length}`;
  }
  return value
    .map((x) => (typeof x === "number" ? formatRuntimeNumber(x) : String(x)))
    .join(", ");
}

const PLACEHOLDER_RE = /\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}/g;

/**
 * Replaces `{key}` tokens using state values and derived values.
 * Known key with null/undefined value renders as `—`. Unknown tokens are left as-is.
 */
export function interpolate(
  text: string,
  values: Record<string, StateValue>,
  derived: Record<string, StateValue> = {},
  stateTypes: Record<string, string> = {}
): string {
  return text.replace(PLACEHOLDER_RE, (full, key: string) => {
    const inDerived = Object.prototype.hasOwnProperty.call(derived, key);
    const inValues = Object.prototype.hasOwnProperty.call(values, key);
    if (!inDerived && !inValues) return full;
    const raw = inDerived ? derived[key] : values[key];
    return formatValueForDisplay(raw, stateTypes[key]);
  });
}
