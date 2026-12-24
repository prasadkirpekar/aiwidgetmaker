// Pure, deterministic v1 -> v2 WidgetSpec converter.
// Reused for migrating all 142 canonical templates (M3) and free "tap to rebuild"
// conversion of legacy v1 user widgets on device (M4).
import {
  ICON_NAME_SET,
  ICONS_REGISTRY,
  SPEC_ID_PATTERN,
  KEY_PATTERN,
  type Expr,
  type ExprOp,
  type Family,
  type FontToken,
  type Shell,
  type Spec,
  type StateDecl,
  type WidgetNode,
} from "./schema";

type AnyRec = Record<string, unknown>;

const FONT_MAP: Record<string, FontToken> = {
  system: "system",
  rounded: "rounded",
  serif: "serif",
  monospaced: "mono",
  menlo: "mono",
  futura: "geometric",
  avenirNext: "humanist",
  helveticaNeue: "grotesk",
  georgia: "editorial",
  americanTypewriter: "typewriter",
  copperplate: "engraved",
  optima: "elegant",
  mono: "mono",
  geometric: "geometric",
  humanist: "humanist",
  grotesk: "grotesk",
  editorial: "editorial",
  typewriter: "typewriter",
  engraved: "engraved",
  elegant: "elegant",
};

const VALID_SHELLS = new Set<Shell>([
  "heroMetric",
  "splitRing",
  "chartCard",
  "checklistCard",
  "countdownHero",
  "stack",
]);

const SF_TO_SEMANTIC = new Map<string, string>();
for (const [sem, entry] of Object.entries(ICONS_REGISTRY)) {
  const existing = SF_TO_SEMANTIC.get(entry.sf);
  // Prefer shorter canonical names (e.g. 'drop' over 'drop-fill', 'train' over 'tram').
  if (!existing || sem.length < existing.length) {
    SF_TO_SEMANTIC.set(entry.sf, sem);
  }
}

function normalizeSfToSemantic(sf: string): string {
  let s = sf.trim().toLowerCase();
  for (const suffix of [".circle.fill", ".square.fill", ".fill", ".circle", ".square"]) {
    if (s.endsWith(suffix)) {
      s = s.slice(0, -suffix.length);
      break;
    }
  }
  return s.replaceAll(".", "-").replace(/[^a-z0-9-]/g, "-").replace(/-+/g, "-").replace(/^-|-$/g, "");
}

export function resolveSemanticIcon(raw: unknown, warnings: string[]): string {
  if (typeof raw !== "string" || !raw.trim()) return "sparkles";
  const trimmed = raw.trim();
  if (ICON_NAME_SET.has(trimmed)) return trimmed;
  const bySf = SF_TO_SEMANTIC.get(trimmed);
  if (bySf) return bySf;
  const normalized = normalizeSfToSemantic(trimmed);
  if (ICON_NAME_SET.has(normalized)) return normalized;
  warnings.push(`Icon '${trimmed}' not found in registry; fell back to 'sparkles'.`);
  return "sparkles";
}

function normalizeHex(raw: unknown): string | undefined {
  if (typeof raw !== "string") return undefined;
  const trimmed = raw.trim();
  if (/^#[0-9A-Fa-f]{6}$/.test(trimmed)) return trimmed;
  if (/^[0-9A-Fa-f]{6}$/.test(trimmed)) return `#${trimmed}`;
  return undefined;
}

function toBoolFlag(val: unknown): boolean {
  if (typeof val === "boolean") return val;
  if (typeof val === "number") return val !== 0;
  if (typeof val === "string") {
    const low = val.trim().toLowerCase();
    return low === "on" || low === "true" || low === "yes" || low === "done" || low === "1";
  }
  return false;
}

function sanitizeKey(raw: string): string {
  if (KEY_PATTERN.test(raw)) return raw;
  const cleaned = raw.replace(/[^a-zA-Z0-9_]/g, "_").replace(/^[^a-zA-Z]+/, "k_");
  return cleaned.slice(0, 32) || "val";
}

const TOKEN_RE = /\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}/g;

function extractTokens(text: string): string[] {
  const out: string[] = [];
  TOKEN_RE.lastIndex = 0;
  let m: RegExpExecArray | null;
  while ((m = TOKEN_RE.exec(text)) !== null) out.push(m[1]);
  return out;
}

function asRec(v: unknown): AnyRec {
  return v && typeof v === "object" && !Array.isArray(v) ? (v as AnyRec) : {};
}

function finiteNum(v: unknown): number | undefined {
  if (typeof v === "number" && Number.isFinite(v)) return v;
  if (typeof v === "string" && /^-?\d+(?:\.\d+)?$/.test(v.trim())) {
    const n = Number(v.trim());
    if (Number.isFinite(n)) return n;
  }
  return undefined;
}

function convertComputedExpr(raw: unknown): Expr | null {
  if (raw === null) return null;
  if (typeof raw === "number" && Number.isFinite(raw)) return raw;
  if (typeof raw === "string" || typeof raw === "boolean") return raw;
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const rec = raw as AnyRec;
  if (typeof rec.$bind === "string") return { ref: sanitizeKey(rec.$bind) };
  if (typeof rec.ref === "string") return { ref: sanitizeKey(rec.ref) };
  if (rec.$expr && typeof rec.$expr === "object") {
    return convertComputedExpr(rec.$expr);
  }
  if (typeof rec.op === "string" && Array.isArray(rec.args)) {
    const op = rec.op === "countWhere" ? "countDone" : rec.op;
    const argsRaw = rec.op === "countWhere" ? rec.args.slice(0, 1) : rec.args;
    const args = argsRaw
      .map((a) => convertComputedExpr(a))
      .filter((a): a is Expr => a !== null);
    return { op: op as ExprOp, args };
  }
  return null;
}

export type ConvertV1Input = {
  spec: AnyRec;
  initialSnapshot?: AnyRec;
  showcaseFamily?: string;
};

export type ConvertV1Result = {
  spec: Spec;
  warnings: string[];
};

export function convertV1ToV2(input: ConvertV1Input): ConvertV1Result {
  const warnings: string[] = [];
  const v1 = input.spec;
  const snap = input.initialSnapshot ?? asRec(v1.initialSnapshot);

  const snapStrings = asRec(snap.strings);
  const snapNumbers = asRec(snap.numbers);
  const snapStringArrays = asRec(snap.stringArrays);
  const snapNumberArrays = asRec(snap.numberArrays);
  const snapTimestamps = asRec(snap.timestamps);
  const snapChecklists = asRec(snap.checklists);
  const v1Components = asRec(v1.components);

  // Track inferred state types, bounds, options, and referenced keys
  const inferredTypes = new Map<string, StateDecl["type"]>();
  const numberMin = new Map<string, number>();
  const numberMax = new Map<string, number>();
  const choiceOptions = new Map<string, string[]>();
  const textFallbacks = new Map<string, string>();
  const referencedKeys = new Set<string>();
  const mutatingKeys = new Set<string>();
  const placeholderKeys = new Set<string>();

  const markType = (key: string, type: StateDecl["type"], priority = 1) => {
    const cur = inferredTypes.get(key);
    referencedKeys.add(key);
    if (!cur || priority >= 2) {
      inferredTypes.set(key, type);
    }
  };

  const trackBounds = (key: string, minV?: number, maxV?: number) => {
    if (minV !== undefined) {
      const prev = numberMin.get(key);
      numberMin.set(key, prev === undefined ? minV : Math.min(prev, minV));
    }
    if (maxV !== undefined) {
      const prev = numberMax.get(key);
      numberMax.set(key, prev === undefined ? maxV : Math.max(prev, maxV));
    }
  };

  const recordPlaceholders = (text: string) => {
    for (const tok of extractTokens(text)) {
      placeholderKeys.add(tok);
      referencedKeys.add(tok);
    }
  };

  const convertAction = (raw: unknown): AnyRec | null => {
    const a = asRec(raw);
    const t = String(a.type ?? "");
    switch (t) {
      case "incrementCounter": {
        const key = sanitizeKey(String(a.counterKey ?? "count"));
        const step = finiteNum(a.step) ?? 1;
        markType(key, "number", 2);
        mutatingKeys.add(key);
        trackBounds(key, finiteNum(a.minValue), finiteNum(a.maxValue));
        const out: AnyRec = { type: "increment", key, step: step === 0 ? 1 : step };
        if (typeof a.wrapToZero === "boolean" && a.wrapToZero) out.wrap = true;
        return out;
      }
      case "undoCounter":
        return { type: "undo" };
      case "toggleChecklistItem": {
        const key = sanitizeKey(String(a.itemsKey ?? "tasks"));
        const index = Math.max(0, Math.trunc(finiteNum(a.itemIndex) ?? 0));
        markType(key, "checklist", 2);
        mutatingKeys.add(key);
        return { type: "toggleItem", key, index };
      }
      case "toggleFlag": {
        const key = sanitizeKey(String(a.flagKey ?? "flag"));
        markType(key, "flag", 2);
        mutatingKeys.add(key);
        return { type: "toggleFlag", key };
      }
      case "cycleState": {
        const key = sanitizeKey(String(a.stateKey ?? "state"));
        markType(key, "choice", 2);
        mutatingKeys.add(key);
        if (Array.isArray(a.options)) {
          const opts = [...new Set(a.options.map((x) => String(x).trim().slice(0, 20)).filter(Boolean))].slice(0, 6);
          if (opts.length >= 2) choiceOptions.set(key, opts);
        }
        return { type: "cycle", key };
      }
      case "setState": {
        const key = sanitizeKey(String(a.stateKey ?? "state"));
        const value = String(a.value ?? "").trim().slice(0, 20);
        markType(key, "choice", 2);
        mutatingKeys.add(key);
        return { type: "set", key, value };
      }
      case "openURL": {
        const url = String(a.urlTemplate ?? a.url ?? "").trim();
        recordPlaceholders(url);
        return { type: "openURL", url };
      }
      case "openAskAI":
        return { type: "askAI" };
      case "refreshData":
        return { type: "refresh" };
      case "confirmableWrite": {
        const source = sanitizeKey(String(a.source ?? "mcp"));
        const write = String(a.mcpToolName ?? a.write ?? "action").slice(0, 64);
        return { type: "confirmWrite", source, write };
      }
      default:
        warnings.push(`Unsupported v1 action '${t}'; converted to askAI.`);
        return { type: "askAI" };
    }
  };

  const convertNode = (raw: unknown, depth = 0, stack = new Set<string>()): WidgetNode | null => {
    if (!raw || typeof raw !== "object" || Array.isArray(raw) || depth > 12) return null;
    const n = raw as AnyRec;
    const t = String(n.type ?? "");

    if (t === "component") {
      const name = String(n.name ?? "");
      if (stack.has(name) || !v1Components[name]) return null;
      const nextStack = new Set(stack);
      nextStack.add(name);
      return convertNode(v1Components[name], depth + 1, nextStack);
    }

    if (t === "familyFilter") {
      const child = convertNode(n.child, depth + 1, stack);
      if (!child) return null;
      if (Array.isArray(n.families) && n.families.length > 0) {
        const fams = n.families.filter(
          (f): f is Family => f === "small" || f === "medium" || f === "large"
        );
        if (fams.length > 0) child.showIn = fams;
      }
      return child;
    }

    const alignVal =
      n.alignment === "leading" || n.alignment === "center" || n.alignment === "trailing"
        ? n.alignment
        : undefined;

    switch (t) {
      case "vStack": {
        const children = (Array.isArray(n.children) ? n.children : [])
          .map((c) => convertNode(c, depth + 1, stack))
          .filter((c): c is WidgetNode => c !== null);
        const out: WidgetNode = { type: "vStack", children };
        if (typeof n.spacing === "number") out.spacing = Math.max(0, Math.min(40, n.spacing));
        if (alignVal) out.align = alignVal;
        if (typeof n.surfaceColor === "string") out.surface = n.surfaceColor;
        return out;
      }
      case "hStack": {
        const children = (Array.isArray(n.children) ? n.children : [])
          .map((c) => convertNode(c, depth + 1, stack))
          .filter((c): c is WidgetNode => c !== null);
        const out: WidgetNode = { type: "hStack", children };
        if (typeof n.spacing === "number") out.spacing = Math.max(0, Math.min(40, n.spacing));
        if (typeof n.surfaceColor === "string") out.surface = n.surfaceColor;
        return out;
      }
      case "zStack": {
        const children = (Array.isArray(n.children) ? n.children : [])
          .map((c) => convertNode(c, depth + 1, stack))
          .filter((c): c is WidgetNode => c !== null);
        const out: WidgetNode = { type: "zStack", children };
        if (alignVal) out.align = alignVal;
        if (typeof n.surfaceColor === "string") out.surface = n.surfaceColor;
        return out;
      }
      case "grid": {
        const children = (Array.isArray(n.children) ? n.children : [])
          .map((c) => convertNode(c, depth + 1, stack))
          .filter((c): c is WidgetNode => c !== null);
        const cols = Math.max(1, Math.min(4, Math.trunc(finiteNum(n.columns) ?? 2)));
        const out: WidgetNode = { type: "grid", columns: cols, children };
        if (typeof n.spacing === "number") out.spacing = Math.max(0, Math.min(32, n.spacing));
        return out;
      }
      case "spacer":
        return { type: "spacer" };
      case "divider":
        return { type: "divider" };
      case "icon": {
        const out: WidgetNode = { type: "icon", name: resolveSemanticIcon(n.sfSymbol ?? n.name, warnings) };
        if (typeof n.size === "number") out.size = Math.max(10, Math.min(64, n.size));
        if (typeof n.color === "string") out.color = n.color;
        if (typeof n.chip === "boolean") out.chip = n.chip;
        return out;
      }
      case "image": {
        let url = typeof n.url === "string" ? n.url.trim() : "";
        if (!url && typeof n.urlBindKey === "string") {
          const bk = sanitizeKey(n.urlBindKey);
          url = `{${bk}}`;
          markType(bk, "text");
        }
        recordPlaceholders(url);
        const out: WidgetNode = { type: "image", url };
        if (typeof n.width === "number") out.width = n.width;
        if (typeof n.height === "number") out.height = n.height;
        if (typeof n.cornerRadius === "number") out.cornerRadius = n.cornerRadius;
        if (n.contentMode === "fill" || n.contentMode === "fit") out.fit = n.contentMode;
        if (typeof n.circular === "boolean") out.circular = n.circular;
        if (typeof n.fallbackSymbol === "string") out.fallbackIcon = resolveSemanticIcon(n.fallbackSymbol, warnings);
        return out;
      }
      case "qrCode": {
        let content = typeof n.content === "string" ? n.content : "";
        if (typeof n.bindKey === "string" && n.bindKey.trim()) {
          const bk = sanitizeKey(n.bindKey);
          if (snapStrings[bk] !== undefined) {
            content = `{${bk}}`;
            markType(bk, "text");
          } else if (content) {
            textFallbacks.set(bk, content);
            content = `{${bk}}`;
            markType(bk, "text");
          }
        }
        recordPlaceholders(content);
        const out: WidgetNode = { type: "qrCode", content: content || "https://aiwidgetmaker.app" };
        if (typeof n.size === "number") out.size = Math.max(36, Math.min(220, n.size));
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "mapSnapshot": {
        const lat =
          typeof n.latBindKey === "string"
            ? (() => {
                const k = sanitizeKey(n.latBindKey);
                markType(k, "number", 2);
                return { ref: k };
              })()
            : (finiteNum(n.latitude) ?? 35.6812);
        const lon =
          typeof n.lonBindKey === "string"
            ? (() => {
                const k = sanitizeKey(n.lonBindKey);
                markType(k, "number", 2);
                return { ref: k };
              })()
            : (finiteNum(n.longitude) ?? 139.7671);
        const out: WidgetNode = { type: "mapSnapshot", latitude: lat, longitude: lon };
        if (typeof n.label === "string") out.label = n.label.slice(0, 40);
        if (typeof n.width === "number") out.width = n.width;
        if (typeof n.height === "number") out.height = n.height;
        if (typeof n.cornerRadius === "number") out.cornerRadius = n.cornerRadius;
        return out;
      }
      case "text": {
        let content = typeof n.content === "string" ? n.content : "";
        if (typeof n.bindKey === "string" && n.bindKey.trim() && !content.includes("{")) {
          const bk = sanitizeKey(n.bindKey);
          if (snapStrings[bk] === undefined && snapNumbers[bk] === undefined && content.length > 0) {
            textFallbacks.set(bk, content);
          }
          content = `{${bk}}`;
        }
        recordPlaceholders(content);
        const style =
          n.style === "caption" || n.style === "kicker" || n.style === "body" || n.style === "headline" || n.style === "metric"
            ? n.style
            : "body";
        const out: WidgetNode = { type: "text", content, style };
        if (typeof n.maxLines === "number") out.maxLines = Math.max(1, Math.min(6, Math.trunc(n.maxLines)));
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "badge": {
        let label = typeof n.label === "string" ? n.label : "";
        if (typeof n.bindKey === "string" && n.bindKey.trim() && !label.includes("{")) {
          const bk = sanitizeKey(n.bindKey);
          if (snapStrings[bk] === undefined && snapNumbers[bk] === undefined && label.length > 0) {
            textFallbacks.set(bk, label);
          }
          label = `{${bk}}`;
        }
        recordPlaceholders(label);
        return {
          type: "badge",
          label: (label || "INFO").slice(0, 48),
          color: typeof n.color === "string" ? n.color : "accent",
        };
      }
      case "deltaBadge": {
        const value = sanitizeKey(String(n.valueBindKey ?? "delta"));
        markType(value, "number", 2);
        const out: WidgetNode = { type: "deltaBadge", value };
        if (typeof n.suffix === "string") out.suffix = n.suffix.slice(0, 12);
        if (typeof n.positiveColor === "string") out.positiveColor = n.positiveColor;
        if (typeof n.negativeColor === "string") out.negativeColor = n.negativeColor;
        return out;
      }
      case "bulletList": {
        const items = sanitizeKey(String(n.bindKey ?? "bullets"));
        markType(items, "list", 2);
        const out: WidgetNode = { type: "bulletList", items };
        if (Array.isArray(n.fallbackItems)) out.fallback = n.fallbackItems.slice(0, 8).map(String);
        return out;
      }
      case "dotMatrix": {
        const value = sanitizeKey(String(n.completedBindKey ?? "done"));
        const goal = sanitizeKey(String(n.totalBindKey ?? "total"));
        markType(value, "number", 2);
        markType(goal, "number", 2);
        const out: WidgetNode = {
          type: "dotMatrix",
          dots: Math.max(1, Math.min(20, Math.trunc(finiteNum(n.totalDots) ?? 5))),
          value,
          goal,
        };
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "progressBar": {
        const value = sanitizeKey(String(n.valueBindKey ?? "value"));
        const goal = sanitizeKey(String(n.goalBindKey ?? "goal"));
        markType(value, "number", 2);
        markType(goal, "number", 2);
        const out: WidgetNode = { type: "progressBar", value, goal };
        if (typeof n.label === "string") {
          recordPlaceholders(n.label);
          out.label = n.label.slice(0, 64);
        }
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "progressRing": {
        const value = sanitizeKey(String(n.valueBindKey ?? "value"));
        const goal = sanitizeKey(String(n.goalBindKey ?? "goal"));
        markType(value, "number", 2);
        markType(goal, "number", 2);
        const out: WidgetNode = { type: "progressRing", value, goal };
        if (typeof n.unitLabel === "string" && n.unitLabel.trim()) out.unit = n.unitLabel.slice(0, 16);
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "activityRings": {
        const rings = (Array.isArray(n.rings) ? n.rings : []).slice(0, 3).map((r) => {
          const rr = asRec(r);
          const value = sanitizeKey(String(rr.valueBindKey ?? "value"));
          const goal = sanitizeKey(String(rr.goalBindKey ?? "goal"));
          markType(value, "number", 2);
          markType(goal, "number", 2);
          return {
            label: String(rr.label ?? "Ring").slice(0, 24),
            value,
            goal,
            color: typeof rr.color === "string" ? rr.color : "accent",
          };
        });
        const out: WidgetNode = { type: "activityRings", rings };
        if (typeof n.size === "number") out.size = Math.max(36, Math.min(140, n.size));
        return out;
      }
      case "gauge": {
        const value = sanitizeKey(String(n.valueBindKey ?? "value"));
        markType(value, "number", 2);
        const min = finiteNum(n.minValue);
        const max = finiteNum(n.maxValue) ?? 100;
        const out: WidgetNode = { type: "gauge", value, max };
        if (min !== undefined) out.min = min;
        if (typeof n.label === "string") {
          recordPlaceholders(n.label);
          out.label = n.label.slice(0, 24);
        }
        if (typeof n.unitLabel === "string") out.unit = n.unitLabel.slice(0, 16);
        if (n.style === "arc" || n.style === "linear") out.style = n.style;
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "barChart": {
        const values = sanitizeKey(String(n.valuesBindKey ?? "values"));
        markType(values, "series", 2);
        const out: WidgetNode = { type: "barChart", values };
        if (typeof n.labelsBindKey === "string") {
          const labels = sanitizeKey(n.labelsBindKey);
          markType(labels, "list", 2);
          out.labels = labels;
        }
        if (typeof n.maxBars === "number") out.maxBars = Math.max(2, Math.min(14, Math.trunc(n.maxBars)));
        if (typeof n.color === "string") out.color = n.color;
        if (typeof n.highlightColor === "string") out.highlightColor = n.highlightColor;
        if (Array.isArray(n.barColors)) out.barColors = n.barColors.slice(0, 14).map(String);
        return out;
      }
      case "sparkline": {
        const values = sanitizeKey(String(n.valuesBindKey ?? "values"));
        markType(values, "series", 2);
        const out: WidgetNode = { type: "sparkline", values };
        if (typeof n.color === "string") out.color = n.color;
        if (typeof n.filled === "boolean") out.filled = n.filled;
        if (typeof n.height === "number") out.height = Math.max(16, Math.min(120, n.height));
        return out;
      }
      case "heatmap": {
        const values = sanitizeKey(String(n.valuesBindKey ?? "values"));
        markType(values, "series", 2);
        const out: WidgetNode = {
          type: "heatmap",
          values,
          columns: Math.max(3, Math.min(14, Math.trunc(finiteNum(n.columns) ?? 7))),
        };
        if (typeof n.color === "string") out.color = n.color;
        if (typeof n.maxIntensity === "number" && n.maxIntensity > 0) out.maxIntensity = n.maxIntensity;
        return out;
      }
      case "stackedBar": {
        const segments = (Array.isArray(n.segments) ? n.segments : []).slice(0, 6).map((seg) => {
          const sr = asRec(seg);
          const value = sanitizeKey(String(sr.valueBindKey ?? "value"));
          markType(value, "number", 2);
          return {
            label: String(sr.label ?? "Seg").slice(0, 24),
            value,
            color: typeof sr.color === "string" ? sr.color : "accent",
          };
        });
        const out: WidgetNode = { type: "stackedBar", segments };
        if (typeof n.height === "number") out.height = Math.max(6, Math.min(28, n.height));
        if (typeof n.showLegend === "boolean") out.legend = n.showLegend;
        return out;
      }
      case "weekStrip":
      case "miniCalendar": {
        const out: WidgetNode = { type: t };
        if (typeof n.highlightedDaysBindKey === "string") {
          const hd = sanitizeKey(n.highlightedDaysBindKey);
          markType(hd, "series", 2);
          out.highlightedDays = hd;
        }
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "relativeDate": {
        const date = sanitizeKey(String(n.timestampBindKey ?? "targetDate"));
        markType(date, "date", 2);
        const out: WidgetNode = { type: "relativeDate", date };
        if (n.style === "relative" || n.style === "timer" || n.style === "offset") out.style = n.style;
        if (typeof n.fallbackText === "string") out.fallback = n.fallbackText.slice(0, 48);
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "scoreGrid": {
        const l = asRec(n.left);
        const r = asRec(n.right);
        const lVal = sanitizeKey(String(l.bindKey ?? "left"));
        const rVal = sanitizeKey(String(r.bindKey ?? "right"));
        markType(lVal, "number", 2);
        markType(rVal, "number", 2);
        return {
          type: "scoreGrid",
          left: {
            label: String(l.label ?? "A").slice(0, 24),
            value: lVal,
            ...(typeof l.color === "string" ? { color: l.color } : {}),
            action: convertAction(l.action) ?? { type: "increment", key: lVal, step: 1 },
          },
          right: {
            label: String(r.label ?? "B").slice(0, 24),
            value: rVal,
            ...(typeof r.color === "string" ? { color: r.color } : {}),
            action: convertAction(r.action) ?? { type: "increment", key: rVal, step: 1 },
          },
        };
      }
      case "checklist": {
        const items = sanitizeKey(String(n.itemsBindKey ?? "tasks"));
        markType(items, "checklist", 2);
        mutatingKeys.add(items);
        const out: WidgetNode = { type: "checklist", items };
        if (typeof n.checkedColor === "string") out.checkedColor = n.checkedColor;
        return out;
      }
      case "actionButton": {
        const label = String(n.label ?? "Action").slice(0, 28);
        recordPlaceholders(label);
        const action = convertAction(n.action);
        if (!action) return null;
        const out: WidgetNode = { type: "actionButton", label, action };
        if (
          n.style === "whitePill" ||
          n.style === "primary" ||
          n.style === "subtle" ||
          n.style === "undoPill"
        ) {
          out.tone = n.style;
        }
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "toggleButton": {
        const value = sanitizeKey(String(n.stateKey ?? "flag"));
        markType(value, "flag", 2);
        mutatingKeys.add(value);
        const out: WidgetNode = {
          type: "toggleButton",
          label: String(n.label ?? "Toggle").slice(0, 28),
          value,
        };
        if (typeof n.onLabel === "string") out.onLabel = n.onLabel.slice(0, 16);
        if (typeof n.offLabel === "string") out.offLabel = n.offLabel.slice(0, 16);
        if (typeof n.onColor === "string") out.onColor = n.onColor;
        if (typeof n.offColor === "string") out.offColor = n.offColor;
        if (typeof n.icon === "string") out.icon = resolveSemanticIcon(n.icon, warnings);
        return out;
      }
      case "stepper": {
        const value = sanitizeKey(String(n.counterKey ?? "count"));
        markType(value, "number", 2);
        mutatingKeys.add(value);
        trackBounds(value, finiteNum(n.minValue), finiteNum(n.maxValue));
        const step = Math.abs(finiteNum(n.step) ?? 1);
        const out: WidgetNode = { type: "stepper", value, step: step > 0 ? step : 1 };
        if (typeof n.label === "string") {
          recordPlaceholders(n.label);
          out.label = n.label.slice(0, 24);
        }
        if (typeof n.unitLabel === "string") out.unit = n.unitLabel.slice(0, 16);
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "quickAddRow": {
        const value = sanitizeKey(String(n.counterKey ?? "count"));
        markType(value, "number", 2);
        mutatingKeys.add(value);
        trackBounds(value, undefined, finiteNum(n.maxValue));
        const amounts = (Array.isArray(n.amounts) ? n.amounts : [1, 2])
          .map((x) => finiteNum(x))
          .filter((x): x is number => x !== undefined && x !== 0)
          .slice(0, 4);
        const out: WidgetNode = {
          type: "quickAddRow",
          value,
          amounts: amounts.length >= 2 ? amounts : [1, 5],
        };
        if (typeof n.unitLabel === "string") out.unit = n.unitLabel.slice(0, 12);
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "statePicker": {
        const value = sanitizeKey(String(n.stateKey ?? "mode"));
        markType(value, "choice", 2);
        mutatingKeys.add(value);
        const opts = Array.isArray(n.options)
          ? [...new Set(n.options.map((x) => String(x).trim().slice(0, 20)).filter(Boolean))].slice(0, 6)
          : ["Low", "High"];
        choiceOptions.set(value, opts.length >= 2 ? opts : ["Low", "High"]);
        const out: WidgetNode = { type: "statePicker", value };
        if (typeof n.color === "string") out.color = n.color;
        return out;
      }
      case "when": {
        const show = convertNode(n.show, depth + 1, stack);
        if (!show) return null;
        const cond = convertWhenCondition(n.condition);
        const out: WidgetNode = { type: "when", condition: cond, show };
        if (n.otherwise) {
          const otherwise = convertNode(n.otherwise, depth + 1, stack);
          if (otherwise) out.otherwise = otherwise;
        }
        return out;
      }
      default:
        warnings.push(`Unsupported v1 node '${t}'; skipped.`);
        return null;
    }
  };

  const convertWhenCondition = (raw: unknown): Expr => {
    const c = asRec(raw);
    const op = String(c.op ?? "");
    const key = typeof c.key === "string" ? sanitizeKey(c.key) : undefined;
    if (key) referencedKeys.add(key);
    switch (op) {
      case "exists":
        return { op: "exists", args: [{ ref: key ?? "value" }] };
      case "stringEquals":
        return { op: "eq", args: [{ ref: key ?? "value" }, String(c.value ?? "")] };
      case "numberAtLeast":
        return { op: "gte", args: [{ ref: key ?? "value" }, finiteNum(c.value) ?? 0] };
      case "numberAtMost":
        return { op: "lte", args: [{ ref: key ?? "value" }, finiteNum(c.value) ?? 0] };
      case "not":
        return { op: "not", args: [convertWhenCondition(c.condition)] };
      case "allOf":
        return {
          op: "and",
          args: (Array.isArray(c.conditions) ? c.conditions : []).map(convertWhenCondition),
        };
      case "anyOf":
        return {
          op: "or",
          args: (Array.isArray(c.conditions) ? c.conditions : []).map(convertWhenCondition),
        };
      default:
        return true;
    }
  };

  // Strip dead undo buttons if a widget has zero mutating controls
  const stripDeadUndo = (node: WidgetNode): WidgetNode | null => {
    if (
      node.type === "actionButton" &&
      (node.action as AnyRec)?.type === "undo" &&
      mutatingKeys.size === 0
    ) {
      warnings.push("Removed unused Undo button (no mutating control present).");
      return null;
    }
    if (Array.isArray(node.children)) {
      node.children = (node.children as WidgetNode[])
        .map(stripDeadUndo)
        .filter((x): x is WidgetNode => x !== null);
    }
    if (node.type === "when") {
      const sh = stripDeadUndo(node.show as WidgetNode);
      if (!sh) return null;
      node.show = sh;
      if (node.otherwise) {
        const ow = stripDeadUndo(node.otherwise as WidgetNode);
        if (ow) node.otherwise = ow;
        else delete node.otherwise;
      }
    }
    return node;
  };

  // Build layout
  const rawLayout = typeof v1.layout === "string" ? v1.layout : "";
  const v1Slots = asRec(v1.slots);
  let layout: Spec["layout"];

  if (VALID_SHELLS.has(rawLayout as Shell) && rawLayout !== "stack" && v1Slots.primary) {
    const slots: Spec["layout"]["slots"] = {
      primary: convertNode(v1Slots.primary) ?? { type: "spacer" },
    };
    for (const sk of ["header", "secondary", "actions", "footer"] as const) {
      if (v1Slots[sk]) {
        const conv = convertNode(v1Slots[sk]);
        if (conv) slots[sk] = conv;
      }
    }
    layout = { shell: rawLayout as Shell, slots };
  } else {
    const primary = convertNode(v1.rootNode) ?? { type: "spacer" };
    layout = { shell: "stack", slots: { primary } };
  }

  for (const sk of ["header", "primary", "secondary", "actions", "footer"] as const) {
    const n = layout.slots[sk];
    if (n) {
      const cleaned = stripDeadUndo(n);
      if (cleaned) layout.slots[sk] = cleaned;
      else if (sk !== "primary") delete layout.slots[sk];
    }
  }

  // Convert accessory (iOS lock screen only)
  let accessory: Spec["accessory"] | undefined;
  if (v1.accessorySummary && typeof v1.accessorySummary === "object") {
    const acc = v1.accessorySummary as AnyRec;
    let title = typeof acc.title === "string" ? acc.title : "";
    if (!title && typeof acc.titleBindKey === "string") title = `{${sanitizeKey(acc.titleBindKey)}}`;
    if (title) {
      recordPlaceholders(title);
      accessory = { title: title.slice(0, 40) };
      let subtitle = typeof acc.subtitle === "string" ? acc.subtitle : "";
      if (!subtitle && typeof acc.subtitleBindKey === "string") {
        subtitle = `{${sanitizeKey(acc.subtitleBindKey)}}`;
      }
      if (subtitle) {
        recordPlaceholders(subtitle);
        accessory.subtitle = subtitle.slice(0, 40);
      }
      if (typeof acc.sfSymbol === "string") {
        accessory.icon = resolveSemanticIcon(acc.sfSymbol, warnings);
      }
    }
  }

  // Convert v1 computed -> v2 derived
  const derived: NonNullable<Spec["derived"]> = [];
  const derivedKeys = new Set<string>();
  const addDerived = (key: string, expr: Expr) => {
    if (derivedKeys.has(key) || derived.length >= 12) return;
    derivedKeys.add(key);
    derived.push({ key, expr });
  };

  if (v1.computed && typeof v1.computed === "object") {
    for (const [k, rawExpr] of Object.entries(v1.computed as AnyRec)) {
      const key = sanitizeKey(k);
      const expr = convertComputedExpr(rawExpr);
      if (expr !== null) addDerived(key, expr);
    }
  }

  // Synthesize implicit v1 checklist tokens when referenced in placeholders
  const checklistKeys = Object.keys(snapChecklists);
  const primaryChecklist =
    checklistKeys.includes("tasks") ? "tasks" : checklistKeys[0];

  if (primaryChecklist) {
    const needsTasksRem = placeholderKeys.has("tasksRemainingLabel") && !derivedKeys.has("tasksRemainingLabel");
    const needsCompleted = placeholderKeys.has("completedCount") && !derivedKeys.has("completedCount");
    const needsTotal = placeholderKeys.has("totalCount") && !derivedKeys.has("totalCount");

    if (needsTasksRem || needsCompleted) {
      referencedKeys.add(primaryChecklist);
      if (!inferredTypes.has(primaryChecklist)) inferredTypes.set(primaryChecklist, "checklist");
      addDerived(
        needsCompleted ? "completedCount" : "doneCount",
        { op: "countDone", args: [{ ref: primaryChecklist }] }
      );
    }
    if (needsTasksRem || needsTotal) {
      referencedKeys.add(primaryChecklist);
      if (!inferredTypes.has(primaryChecklist)) inferredTypes.set(primaryChecklist, "checklist");
      addDerived("totalCount", { op: "length", args: [{ ref: primaryChecklist }] });
    }
    if (needsTasksRem) {
      const doneRef = needsCompleted ? "completedCount" : "doneCount";
      const remainingExpr: Expr = {
        op: "sub",
        args: [{ ref: "totalCount" }, { ref: doneRef }],
      };
      addDerived("tasksRemainingLabel", {
        op: "if",
        args: [
          { op: "eq", args: [remainingExpr, 0] },
          "All done",
          { op: "concat", args: [remainingExpr, " left"] },
        ],
      });
    }
  }

  // Collect any refs inside derived expressions so their backing state keys are retained
  const collectExprRefs = (e: Expr) => {
    if (!e || typeof e !== "object") return;
    if ("ref" in e) {
      if (!derivedKeys.has(e.ref)) referencedKeys.add(e.ref);
      return;
    }
    for (const a of e.args) collectExprRefs(a);
  };
  for (const d of derived) collectExprRefs(d.expr);

  // Build typed state[] strictly for referenced keys not shadowed by derived[]
  const state: StateDecl[] = [];
  for (const key of referencedKeys) {
    if (derivedKeys.has(key)) continue;
    if (state.length >= 24) break;

    const explicitType = inferredTypes.get(key);
    const hasChecklist = Array.isArray(snapChecklists[key]);
    const hasTimestamp = typeof snapTimestamps[key] === "string";
    const hasSeries = Array.isArray(snapNumberArrays[key]);
    const hasList = Array.isArray(snapStringArrays[key]);
    const hasNumber = finiteNum(snapNumbers[key]) !== undefined;
    const hasString = typeof snapStrings[key] === "string";

    if (explicitType === "choice") {
      const opts = choiceOptions.get(key) ?? ["Low", "High"];
      const rawInit = hasString ? String(snapStrings[key]).trim().slice(0, 20) : opts[0];
      state.push({
        key,
        type: "choice",
        options: opts,
        initial: opts.includes(rawInit) ? rawInit : opts[0],
      });
    } else if (explicitType === "flag") {
      const raw = snapStrings[key] ?? snapNumbers[key] ?? false;
      state.push({ key, type: "flag", initial: toBoolFlag(raw) });
    } else if (explicitType === "checklist" || (!explicitType && hasChecklist)) {
      const rawItems = Array.isArray(snapChecklists[key]) ? (snapChecklists[key] as unknown[]) : [];
      const items = rawItems
        .slice(0, 12)
        .map((it) => {
          const r = asRec(it);
          const lbl = String(r.label ?? r.title ?? r.text ?? "Item").trim().slice(0, 40) || "Item";
          return { label: lbl, done: Boolean(r.done) };
        });
      state.push({
        key,
        type: "checklist",
        initial: items.length > 0 ? items : [{ label: "First item", done: false }],
      });
    } else if (explicitType === "date" || (!explicitType && hasTimestamp)) {
      const rawDate = hasTimestamp ? String(snapTimestamps[key]) : null;
      state.push({ key, type: "date", initial: rawDate });
    } else if (explicitType === "series" || (!explicitType && hasSeries)) {
      const arr = Array.isArray(snapNumberArrays[key])
        ? (snapNumberArrays[key] as unknown[]).map(finiteNum).filter((n): n is number => n !== undefined).slice(0, 60)
        : [];
      state.push({ key, type: "series", initial: arr });
    } else if (explicitType === "list" || (!explicitType && hasList)) {
      const arr = Array.isArray(snapStringArrays[key])
        ? (snapStringArrays[key] as unknown[]).map((x) => String(x).slice(0, 120)).slice(0, 20)
        : [];
      state.push({ key, type: "list", initial: arr });
    } else if (explicitType === "number" || (!explicitType && hasNumber)) {
      const init = finiteNum(snapNumbers[key]) ?? 0;
      let min = numberMin.get(key);
      let max = numberMax.get(key);
      if (min !== undefined && init < min) min = init;
      if (max !== undefined && init > max) max = init;
      if (min !== undefined && max !== undefined && max <= min) max = min + 1;
      const decl: StateDecl = { key, type: "number", initial: init };
      if (min !== undefined) decl.min = min;
      if (max !== undefined) decl.max = max;
      state.push(decl);
    } else {
      const rawStr = hasString
        ? String(snapStrings[key])
        : textFallbacks.get(key) ?? (hasNumber ? String(snapNumbers[key]) : "");
      state.push({ key, type: "text", initial: rawStr.slice(0, 200) });
    }
  }

  // Style block
  const bg = normalizeHex(v1.customBgHex);
  const bgEnd = normalizeHex(v1.customBgEndHex);
  const ink = normalizeHex(v1.customInkHex);
  const style: Spec["style"] = {
    theme: (typeof v1.surfaceTheme === "string" ? v1.surfaceTheme : "adaptive") as Spec["style"]["theme"],
  };
  if (typeof v1.backgroundGradientTo === "string") {
    style.gradientTo = v1.backgroundGradientTo as Spec["style"]["gradientTo"];
  }
  if (typeof v1.gradientDirection === "string") {
    style.gradientDirection = v1.gradientDirection as Spec["style"]["gradientDirection"];
  }
  if (typeof v1.accentColor === "string") {
    style.accent = v1.accentColor as Spec["style"]["accent"];
  }
  if (typeof v1.fontDesign === "string" && FONT_MAP[v1.fontDesign]) {
    style.font = FONT_MAP[v1.fontDesign];
  }
  if (bg || bgEnd || ink) {
    style.custom = {
      ...(bg ? { bg } : {}),
      ...(bgEnd ? { bgEnd } : {}),
      ...(ink ? { ink } : {}),
    };
  }
  if (typeof v1.borderStyle === "string" && v1.borderStyle !== "none") {
    style.border = v1.borderStyle as Spec["style"]["border"];
  }
  if (typeof v1.backgroundPattern === "string" && v1.backgroundPattern !== "none") {
    style.pattern = v1.backgroundPattern as Spec["style"]["pattern"];
  }
  if (v1.typographyScale === "large") {
    style.typeScale = "large";
  }

  const rawFam = v1.preferredFamily ?? input.showcaseFamily ?? "medium";
  const family: Family = rawFam === "small" || rawFam === "large" ? rawFam : "medium";
  const rawId = typeof v1.id === "string" ? v1.id.trim().toLowerCase() : "";
  const id = SPEC_ID_PATTERN.test(rawId) ? rawId : undefined;
  const title = (typeof v1.title === "string" ? v1.title.trim() : "Custom Widget").slice(0, 32) || "Custom Widget";

  const spec: Spec = {
    format: 2,
    ...(id ? { id } : {}),
    title,
    family,
    style,
    state,
    ...(derived.length > 0 ? { derived } : {}),
    sources: [],
    layout,
    ...(accessory ? { accessory } : {}),
  };

  return { spec, warnings };
}
