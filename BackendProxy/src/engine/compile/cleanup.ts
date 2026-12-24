import {
  BorderStyleSchema,
  ButtonToneSchema,
  ColorTokenSchema,
  DateStyleSchema,
  FamilySchema,
  FontTokenSchema,
  GaugeStyleSchema,
  GradientDirectionSchema,
  ImageFitSchema,
  PatternTokenSchema,
  RefreshCadenceSchema,
  ShellSchema,
  StackAlignSchema,
  TextStyleSchema,
  ThemeTokenSchema,
  TypeScaleSchema,
} from "../schema";

function makeCaseMap(values: readonly string[]): Map<string, string> {
  return new Map(values.map((v) => [v.toLowerCase(), v]));
}

const ENUM_MAPS: Record<string, Map<string, string>> = {
  theme: makeCaseMap(ThemeTokenSchema.options),
  gradientTo: makeCaseMap(ThemeTokenSchema.options),
  gradientDirection: makeCaseMap(GradientDirectionSchema.options),
  accent: makeCaseMap(ColorTokenSchema.options),
  color: makeCaseMap(ColorTokenSchema.options),
  positiveColor: makeCaseMap(ColorTokenSchema.options),
  negativeColor: makeCaseMap(ColorTokenSchema.options),
  onColor: makeCaseMap(ColorTokenSchema.options),
  offColor: makeCaseMap(ColorTokenSchema.options),
  checkedColor: makeCaseMap(ColorTokenSchema.options),
  highlightColor: makeCaseMap(ColorTokenSchema.options),
  surface: makeCaseMap(ColorTokenSchema.options),
  font: makeCaseMap(FontTokenSchema.options),
  border: makeCaseMap(BorderStyleSchema.options),
  pattern: makeCaseMap(PatternTokenSchema.options),
  typeScale: makeCaseMap(TypeScaleSchema.options),
  family: makeCaseMap(FamilySchema.options),
  shell: makeCaseMap(ShellSchema.options),
  align: makeCaseMap(StackAlignSchema.options),
  style_text: makeCaseMap(TextStyleSchema.options),
  style_gauge: makeCaseMap(GaugeStyleSchema.options),
  style_date: makeCaseMap(DateStyleSchema.options),
  tone: makeCaseMap(ButtonToneSchema.options),
  fit: makeCaseMap(ImageFitSchema.options),
  refresh: makeCaseMap(RefreshCadenceSchema.options),
};

const NUMERIC_NODE_KEYS = new Set([
  "spacing",
  "columns",
  "size",
  "width",
  "height",
  "cornerRadius",
  "maxLines",
  "dots",
  "min",
  "max",
  "maxBars",
  "maxIntensity",
  "step",
  "index",
  "latitude",
  "longitude",
]);

const HEX_PALETTE_KEYS = new Set(["bg", "bgEnd", "ink"]);

function coerceNumericString(val: unknown): unknown {
  if (typeof val !== "string") return val;
  const trimmed = val.trim();
  if (!/^-?\d+(?:\.\d+)?$/.test(trimmed)) return val;
  const n = Number(trimmed);
  return Number.isFinite(n) ? n : val;
}

function normalizeEnumString(key: string, val: unknown, parentType?: string): unknown {
  if (typeof val !== "string") return val;
  let map = ENUM_MAPS[key];
  if (key === "style") {
    if (parentType === "text") map = ENUM_MAPS.style_text;
    else if (parentType === "gauge") map = ENUM_MAPS.style_gauge;
    else if (parentType === "relativeDate") map = ENUM_MAPS.style_date;
  }
  if (!map) return val;
  return map.get(val.toLowerCase()) ?? val;
}

function cleanValue(val: unknown, key?: string, parentType?: string): unknown {
  if (typeof val === "string") {
    // Preserve whitespace inside expression literals (e.g. concat args like " ml left" or " left").
    if (parentType === "expr") return val;
    const trimmed = val.trim();
    if (key && NUMERIC_NODE_KEYS.has(key) && parentType !== "state_text" && parentType !== "expr") {
      return coerceNumericString(trimmed);
    }
    if (key && HEX_PALETTE_KEYS.has(key) && /^[0-9A-Fa-f]{6}$/.test(trimmed)) {
      return `#${trimmed}`;
    }
    if (key === "format" && trimmed === "2") return 2;
    return normalizeEnumString(key ?? "", trimmed, parentType);
  }

  if (Array.isArray(val)) {
    if (key === "showIn" || key === "barColors") {
      const map = key === "showIn" ? ENUM_MAPS.family : ENUM_MAPS.color;
      return val.map((item) =>
        typeof item === "string" ? (map.get(item.trim().toLowerCase()) ?? item.trim()) : item
      );
    }
    if (key === "amounts" || key === "initial" && parentType === "series") {
      return val.map((item) => coerceNumericString(item));
    }
    return val.map((item) => cleanValue(item, undefined, parentType === "expr" || key === "args" ? "expr" : undefined));
  }

  if (val && typeof val === "object") {
    const rec = val as Record<string, unknown>;
    const objType = typeof rec.type === "string" ? rec.type : undefined;
    const isStateDecl = objType !== undefined && (
      objType === "number" ||
      objType === "text" ||
      objType === "flag" ||
      objType === "choice" ||
      objType === "date" ||
      objType === "list" ||
      objType === "series" ||
      objType === "checklist"
    );
    const isExpr = "op" in rec && Array.isArray(rec.args);
    const out: Record<string, unknown> = {};

    for (const [k, v] of Object.entries(rec)) {
      // Drop nulls except where null is a meaningful literal (date initial, expr args, notice).
      if (v === null) {
        const keepNull =
          (objType === "date" && k === "initial") ||
          isExpr;
        if (keepNull) out[k] = null;
        continue;
      }

      // Drop accidental embedded designBrief inside spec.
      if (key === undefined && k === "designBrief") continue;

      if (isStateDecl && k === "initial") {
        if (objType === "number") {
          out[k] = coerceNumericString(v);
        } else if (objType === "series" && Array.isArray(v)) {
          out[k] = v.map((x) => coerceNumericString(x));
        } else if (objType === "text") {
          out[k] = typeof v === "string" ? v.trim() : v;
        } else {
          out[k] = cleanValue(v, k, objType);
        }
        continue;
      }

      if (k === "format" && v === "2") {
        out[k] = 2;
        continue;
      }

      out[k] = cleanValue(
        v,
        k,
        isExpr ? "expr" : isStateDecl ? `state_${objType}` : objType
      );
    }
    return out;
  }

  return val;
}

/**
 * Lossless cleanup only:
 * - removes null optional properties (emitted by strict structured-output modes)
 * - trims strings
 * - lowercases/canonicalizes enum tokens that match case-insensitively
 * - converts numeric strings in known numeric fields
 * Never invents values, coerces bare strings into refs, or mutates semantics.
 */
export function cleanupSpecObject(spec: Record<string, unknown>): Record<string, unknown> {
  return cleanValue(spec) as Record<string, unknown>;
}
