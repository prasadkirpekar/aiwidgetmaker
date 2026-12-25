import type { Expr, Spec } from "../schema";
import type { StateValue } from "./types";

export function formatRuntimeNumber(n: number): string {
  if (!Number.isFinite(n)) return "0";
  if (Number.isInteger(n)) return String(n);
  const rounded = Math.round(n * 100) / 100;
  return Number.isInteger(rounded)
    ? String(rounded)
    : rounded.toFixed(2).replace(/0+$/, "").replace(/\.$/, "");
}

function asNumber(v: StateValue): number | null {
  return typeof v === "number" && Number.isFinite(v) ? v : null;
}

function asBoolean(v: StateValue): boolean | null {
  return typeof v === "boolean" ? v : null;
}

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

function isNonEmpty(v: StateValue): boolean {
  if (v === null || v === undefined) return false;
  if (typeof v === "string") return v.length > 0;
  if (Array.isArray(v)) return v.length > 0;
  return true;
}

function valueToString(v: StateValue): string {
  if (v === null || v === undefined) return "";
  if (typeof v === "number") return formatRuntimeNumber(v);
  if (typeof v === "boolean") return v ? "true" : "false";
  if (typeof v === "string") return v;
  if (isChecklist(v)) return `${v.filter((i) => i.done).length}/${v.length}`;
  return v.map((x) => (typeof x === "number" ? formatRuntimeNumber(x) : String(x))).join(", ");
}

const DATE_ONLY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;
const ISO_DATETIME_PREFIX_RE = /^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.(\d+))?)?(?:Z|[+-]\d{2}:\d{2})?)?$/;

/**
 * Validates that an ISO-8601 date or timestamp string has a real calendar date
 * (e.g. rejects "2026-02-30" or "2026-13-01" which JS Date.parse silently rolls over).
 */
export function isValidCalendarDateString(raw: string): boolean {
  const trimmed = raw.trim();
  const m = ISO_DATETIME_PREFIX_RE.exec(trimmed);
  if (!m) return false;
  const year = Number(m[1]);
  const month = Number(m[2]);
  const day = Number(m[3]);
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;
  const check = new Date(Date.UTC(year, month - 1, day));
  if (
    check.getUTCFullYear() !== year ||
    check.getUTCMonth() !== month - 1 ||
    check.getUTCDate() !== day
  ) {
    return false;
  }
  if (m[4] !== undefined) {
    const hh = Number(m[4]);
    const mm = Number(m[5]);
    const ss = m[6] !== undefined ? Number(m[6]) : 0;
    if (hh > 23 || mm > 59 || ss > 59) return false;
    return Number.isFinite(Date.parse(trimmed));
  }
  return true;
}

/**
 * Parses an ISO date string into a local-calendar day index (UTC midnight of local Y-M-D),
 * immune to DST 23h/25h transitions:
 * - Date-only "YYYY-MM-DD" is treated as that local calendar date directly.
 * - Full ISO timestamps with time/offset are converted to local Y/M/D components.
 */
function parseLocalCalendarDayMs(raw: string): number | null {
  const trimmed = raw.trim();
  if (!isValidCalendarDateString(trimmed)) return null;
  const dateOnly = DATE_ONLY_RE.exec(trimmed);
  if (dateOnly) {
    return Date.UTC(Number(dateOnly[1]), Number(dateOnly[2]) - 1, Number(dateOnly[3]));
  }
  const ms = Date.parse(trimmed);
  if (!Number.isFinite(ms)) return null;
  const d = new Date(ms);
  return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
}

export function evaluateExpr(
  expr: Expr,
  scope: Record<string, StateValue>,
  now: Date
): StateValue {
  if (expr === null) return null;
  if (
    typeof expr === "number" ||
    typeof expr === "string" ||
    typeof expr === "boolean"
  ) {
    return expr;
  }
  if ("ref" in expr) {
    return scope[expr.ref] !== undefined ? scope[expr.ref] : null;
  }

  const { op, args } = expr;
  // Short-circuit `if` so untaken branches aren't needlessly evaluated.
  if (op === "if") {
    if (args.length !== 3) return null;
    const cond = evaluateExpr(args[0], scope, now);
    return cond === true
      ? evaluateExpr(args[1], scope, now)
      : evaluateExpr(args[2], scope, now);
  }

  const vals = args.map((a) => evaluateExpr(a, scope, now));

  switch (op) {
    case "add": {
      let sum = 0;
      for (const v of vals) {
        const n = asNumber(v);
        if (n === null) return null;
        sum += n;
      }
      return sum;
    }
    case "sub": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a - b : null;
    }
    case "mul": {
      let prod = 1;
      for (const v of vals) {
        const n = asNumber(v);
        if (n === null) return null;
        prod *= n;
      }
      return prod;
    }
    case "div": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      if (a === null || b === null) return null;
      return b === 0 ? 0 : a / b;
    }
    case "min": {
      const nums = vals.map(asNumber);
      if (nums.some((n) => n === null)) return null;
      return Math.min(...(nums as number[]));
    }
    case "max": {
      const nums = vals.map(asNumber);
      if (nums.some((n) => n === null)) return null;
      return Math.max(...(nums as number[]));
    }
    case "abs": {
      const n = asNumber(vals[0]);
      if (n === null) return null;
      const out = Math.abs(n);
      return Object.is(out, -0) ? 0 : out;
    }
    case "round": {
      const n = asNumber(vals[0]);
      if (n === null) return null;
      const decimals = vals.length >= 2 ? (asNumber(vals[1]) ?? 0) : 0;
      const factor = Math.pow(10, Math.max(0, Math.min(6, Math.trunc(decimals))));
      const out = Math.round(n * factor) / factor;
      return Object.is(out, -0) ? 0 : out;
    }
    case "concat":
      return vals.map(valueToString).join("");
    case "plural": {
      const n = asNumber(vals[0]);
      if (n === null) return valueToString(vals[2] ?? "");
      const singular = valueToString(vals[1]);
      const plural = valueToString(vals[2]);
      if (n === 0 && vals.length >= 4 && vals[3] !== null && vals[3] !== undefined) {
        return valueToString(vals[3]);
      }
      return Math.abs(n) === 1 ? singular : plural;
    }
    case "coalesce":
      for (const v of vals) {
        if (isNonEmpty(v)) return v;
      }
      return null;
    case "length": {
      const v = vals[0];
      if (typeof v === "string" || Array.isArray(v)) return v.length;
      return 0;
    }
    case "countDone": {
      const v = vals[0];
      if (!isChecklist(v)) return 0;
      return v.filter((i) => i.done).length;
    }
    case "eq":
      return vals[0] === vals[1];
    case "gte": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a >= b : false;
    }
    case "lte": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a <= b : false;
    }
    case "and": {
      const bools = vals.map(asBoolean);
      if (bools.some((b) => b === null)) return false;
      return (bools as boolean[]).every(Boolean);
    }
    case "or": {
      const bools = vals.map(asBoolean);
      if (bools.some((b) => b === null)) return false;
      return (bools as boolean[]).some(Boolean);
    }
    case "not":
      return vals[0] !== true;
    case "exists":
      return isNonEmpty(vals[0]);
    case "daysUntil": {
      if (typeof vals[0] !== "string") return null;
      const targetDay = parseLocalCalendarDayMs(vals[0]);
      if (targetDay === null) return null;
      const nowDay = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
      const out = Math.round((targetDay - nowDay) / 86_400_000);
      return Object.is(out, -0) ? 0 : out;
    }
    default:
      return null;
  }
}

function collectRefs(expr: Expr, out: Set<string>): void {
  if (!expr || typeof expr !== "object") return;
  if ("ref" in expr) {
    out.add(expr.ref);
    return;
  }
  for (const a of expr.args) collectRefs(a, out);
}

/** Evaluates spec.derived in topological dependency order. */
export function evaluateDerived(
  spec: Spec,
  values: Record<string, StateValue>,
  now: Date = new Date()
): Record<string, StateValue> {
  const decls = spec.derived ?? [];
  if (decls.length === 0) return {};

  const byKey = new Map(decls.map((d) => [d.key, d.expr]));
  const scope: Record<string, StateValue> = { ...values };
  const derived: Record<string, StateValue> = {};
  const visiting = new Set<string>();
  const visited = new Set<string>();

  function visit(key: string): void {
    if (visited.has(key) || visiting.has(key)) return;
    const expr = byKey.get(key);
    if (expr === undefined) return;
    visiting.add(key);
    const refs = new Set<string>();
    collectRefs(expr, refs);
    for (const r of refs) {
      if (byKey.has(r)) visit(r);
    }
    visiting.delete(key);
    visited.add(key);
    const val = evaluateExpr(expr, scope, now);
    derived[key] = val;
    scope[key] = val;
  }

  for (const d of decls) visit(d.key);
  return derived;
}
