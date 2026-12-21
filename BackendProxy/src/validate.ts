// Strict server-side WidgetSpec validator mirroring SharedKit WidgetSpecValidator.swift.
// Returns crisp field-level error strings so ChatGPT/Claude can self-correct in 1 turn.

import { VALID_THEMES } from "./themes";
export { VALID_THEMES };
export const VALID_COLORS = new Set([
  "ink", "muted", "accent", "blue", "indigo", "purple", "pink", "coral",
  "red", "orange", "amber", "yellow", "lime", "green", "mint", "teal", "cyan",
]);
export const VALID_FONTS = new Set([
  "system", "rounded", "serif", "monospaced", "avenirNext", "futura",
  "georgia", "helveticaNeue", "americanTypewriter", "menlo", "copperplate", "optima",
]);
export const VALID_TEXT_STYLES = new Set(["caption", "kicker", "body", "headline", "metric"]);
export const VALID_NODE_TYPES = new Set([
  "vStack", "hStack", "zStack", "grid", "familyFilter", "spacer", "divider",
  "icon", "image", "qrCode", "mapSnapshot", "text", "badge", "deltaBadge",
  "bulletList", "dotMatrix", "progressBar", "progressRing", "activityRings",
  "gauge", "barChart", "sparkline", "heatmap", "stackedBar", "weekStrip",
  "miniCalendar", "relativeDate", "scoreGrid", "checklist", "actionButton",
  "toggleButton", "stepper", "quickAddRow", "statePicker", "refreshButton",
]);
export const VALID_ACTION_TYPES = new Set([
  "incrementCounter", "undoCounter", "toggleChecklistItem", "toggleFlag",
  "cycleState", "setState", "openURL", "openAskAI", "confirmableWrite", "refreshData",
]);

const SF_SYMBOL_RE = /^[A-Za-z0-9._-]{1,64}$/;
const MAX_DEPTH = 6;
const MAX_NODES = 40;

function childNodes(node: Record<string, unknown>): Record<string, unknown>[] {
  const out: Record<string, unknown>[] = [];
  if (Array.isArray(node.children)) {
    for (const c of node.children) {
      if (c && typeof c === "object" && !Array.isArray(c)) out.push(c as Record<string, unknown>);
    }
  }
  if (node.child && typeof node.child === "object" && !Array.isArray(node.child)) {
    out.push(node.child as Record<string, unknown>);
  }
  return out;
}

function treeDepth(node: Record<string, unknown>): number {
  const kids = childNodes(node);
  if (kids.length === 0) return 1;
  return 1 + Math.max(...kids.map(treeDepth));
}

function nodeCount(node: Record<string, unknown>): number {
  return 1 + childNodes(node).reduce((acc, k) => acc + nodeCount(k), 0);
}

function isValidHttpsUrl(raw: string): { ok: true; host: string } | { ok: false } {
  if (!raw.toLowerCase().startsWith("https://")) return { ok: false };
  try {
    const safe = raw.replace(/\{[^}]+\}/g, "placeholder");
    const u = new URL(safe);
    if (u.protocol !== "https:" || !u.hostname) return { ok: false };
    return { ok: true, host: u.hostname.toLowerCase() };
  } catch {
    return { ok: false };
  }
}

function validateAction(
  action: Record<string, unknown>,
  allowedDomains: Set<string>,
  errors: string[],
  path: string
): void {
  const type = typeof action.type === "string" ? action.type : "";
  if (!VALID_ACTION_TYPES.has(type)) {
    errors.push(`${path}.type '${type}' is invalid.`);
    return;
  }
  if (type === "openURL") {
    const tpl = typeof action.urlTemplate === "string" ? action.urlTemplate : "";
    const host = typeof action.domainHost === "string" ? action.domainHost.toLowerCase() : "";
    const parsed = isValidHttpsUrl(tpl);
    if (!parsed.ok) {
      errors.push(`${path}.urlTemplate '${tpl}' must start with https://.`);
      return;
    }
    if (!host || host !== parsed.host) {
      errors.push(`${path}.domainHost '${host}' must match URL host '${parsed.host}'.`);
    }
    if (!allowedDomains.has(parsed.host)) {
      errors.push(`${path}: domain '${parsed.host}' must be listed in spec.allowedDomains.`);
    }
  } else if (type === "incrementCounter") {
    const step = Number(action.step ?? 1);
    if (!Number.isFinite(step) || step === 0 || Math.abs(step) > 10000) {
      errors.push(`${path}.step must be finite, non-zero, and <= 10000.`);
    }
    if (action.minValue !== undefined && action.maxValue !== undefined) {
      if (Number(action.maxValue) <= Number(action.minValue)) {
        errors.push(`${path}.maxValue must be > minValue.`);
      }
    }
  } else if (type === "toggleFlag") {
    if (typeof action.flagKey !== "string" || !action.flagKey) {
      errors.push(`${path}.flagKey must not be empty.`);
    }
  } else if (type === "cycleState") {
    const opts = Array.isArray(action.options) ? action.options : [];
    if (
      typeof action.stateKey !== "string" || !action.stateKey ||
      opts.length < 2 || opts.length > 6 ||
      opts.some((o) => typeof o !== "string" || o.length < 1 || o.length > 20)
    ) {
      errors.push(`${path} cycleState requires stateKey and 2..6 options (1..20 chars).`);
    }
  } else if (type === "setState") {
    if (
      typeof action.stateKey !== "string" || !action.stateKey ||
      typeof action.value !== "string" || action.value.length < 1 || action.value.length > 20
    ) {
      errors.push(`${path} setState requires stateKey and value (1..20 chars).`);
    }
  }
}

function validateNode(
  node: Record<string, unknown>,
  allowedDomains: Set<string>,
  errors: string[],
  path: string
): void {
  const type = typeof node.type === "string" ? node.type : "";
  if (!VALID_NODE_TYPES.has(type)) {
    errors.push(`${path}.type '${type}' is unknown.`);
    return;
  }

  switch (type) {
    case "text": {
      const style = typeof node.style === "string" ? node.style : "body";
      if (!VALID_TEXT_STYLES.has(style)) {
        errors.push(`${path}.style '${style}' must be caption|kicker|body|headline|metric.`);
      }
      if (node.maxLines !== undefined) {
        const ml = Number(node.maxLines);
        if (!Number.isInteger(ml) || ml < 1 || ml > 6) {
          errors.push(`${path}.maxLines must be an integer 1..6.`);
        }
      }
      break;
    }
    case "icon": {
      const sym = typeof node.sfSymbol === "string" ? node.sfSymbol : "";
      if (!SF_SYMBOL_RE.test(sym)) {
        errors.push(`${path}.sfSymbol '${sym}' is invalid.`);
      }
      if (node.size !== undefined) {
        const sz = Number(node.size);
        if (!Number.isFinite(sz) || sz < 10 || sz > 64) {
          errors.push(`${path}.size must be 10..64.`);
        }
      }
      break;
    }
    case "dotMatrix": {
      const td = Number(node.totalDots);
      if (!Number.isInteger(td) || td < 1 || td > 20) {
        errors.push(`${path}.totalDots must be an integer 1..20.`);
      }
      break;
    }
    case "grid": {
      const cols = Number(node.columns);
      if (!Number.isInteger(cols) || cols < 1 || cols > 4) {
        errors.push(`${path}.columns must be an integer 1..4.`);
      }
      break;
    }
    case "barChart": {
      if (node.maxBars !== undefined) {
        const mb = Number(node.maxBars);
        if (!Number.isInteger(mb) || mb < 2 || mb > 14) {
          errors.push(`${path}.maxBars must be an integer 2..14.`);
        }
      }
      if (Array.isArray(node.barColors) && node.barColors.length > 14) {
        errors.push(`${path}.barColors max 14 entries.`);
      }
      break;
    }
    case "actionButton": {
      const lbl = typeof node.label === "string" ? node.label : "";
      if (!lbl || lbl.length > 28) {
        errors.push(`${path}.label must be 1..28 chars.`);
      }
      if (!node.action || typeof node.action !== "object") {
        errors.push(`${path}.action is required.`);
      } else {
        validateAction(node.action as Record<string, unknown>, allowedDomains, errors, `${path}.action`);
      }
      break;
    }
    case "badge": {
      const lbl = typeof node.label === "string" ? node.label : "";
      if (!lbl || lbl.length > 32) {
        errors.push(`${path}.label must be 1..32 chars.`);
      }
      break;
    }
    case "bulletList": {
      if (Array.isArray(node.fallbackItems) && node.fallbackItems.length > 8) {
        errors.push(`${path}.fallbackItems max 8 items.`);
      }
      break;
    }
    case "familyFilter": {
      if (!Array.isArray(node.families) || node.families.length === 0) {
        errors.push(`${path}.families must be a non-empty array.`);
      }
      break;
    }
    case "image": {
      const hasBind = typeof node.urlBindKey === "string" && node.urlBindKey.length > 0;
      const hasUrl = typeof node.url === "string" && node.url.length > 0;
      if (!hasBind && !hasUrl) {
        errors.push(`${path} requires urlBindKey or url.`);
      }
      if (hasUrl && !isValidHttpsUrl(node.url as string).ok) {
        errors.push(`${path}.url must use https://.`);
      }
      break;
    }
    case "qrCode": {
      const content = typeof node.content === "string" ? node.content : "";
      const bindKey = typeof node.bindKey === "string" ? node.bindKey : "";
      if (!content && !bindKey) errors.push(`${path} requires content or bindKey.`);
      if (content.length > 512) errors.push(`${path}.content max 512 chars.`);
      if (node.size !== undefined && (Number(node.size) < 36 || Number(node.size) > 220)) {
        errors.push(`${path}.size must be 36..220.`);
      }
      break;
    }
    case "sparkline": {
      if (typeof node.valuesBindKey !== "string" || !node.valuesBindKey) {
        errors.push(`${path}.valuesBindKey is required.`);
      }
      if (node.height !== undefined && (Number(node.height) < 16 || Number(node.height) > 120)) {
        errors.push(`${path}.height must be 16..120.`);
      }
      break;
    }
    case "gauge": {
      const minV = Number(node.minValue ?? 0);
      const maxV = Number(node.maxValue ?? 100);
      if (typeof node.valueBindKey !== "string" || !node.valueBindKey || !Number.isFinite(minV) || !Number.isFinite(maxV) || maxV <= minV) {
        errors.push(`${path} gauge requires valueBindKey and maxValue > minValue.`);
      }
      break;
    }
    case "activityRings": {
      const rings = Array.isArray(node.rings) ? node.rings : [];
      if (rings.length < 1 || rings.length > 3) {
        errors.push(`${path}.rings requires 1..3 entries.`);
      }
      break;
    }
    case "heatmap": {
      const cols = Number(node.columns);
      if (typeof node.valuesBindKey !== "string" || !node.valuesBindKey || !Number.isInteger(cols) || cols < 3 || cols > 14) {
        errors.push(`${path} heatmap requires valuesBindKey and columns 3..14.`);
      }
      break;
    }
    case "stackedBar": {
      const segs = Array.isArray(node.segments) ? node.segments : [];
      if (segs.length < 2 || segs.length > 6) {
        errors.push(`${path}.segments requires 2..6 entries.`);
      }
      break;
    }
    case "scoreGrid": {
      for (const side of ["left", "right"] as const) {
        const tile = node[side] as Record<string, unknown> | undefined;
        if (!tile || typeof tile !== "object" || !tile.action || typeof tile.action !== "object") {
          errors.push(`${path}.${side} with action is required.`);
        } else {
          validateAction(tile.action as Record<string, unknown>, allowedDomains, errors, `${path}.${side}.action`);
        }
      }
      break;
    }
    case "toggleButton": {
      const lbl = typeof node.label === "string" ? node.label : "";
      if (!lbl || lbl.length > 28 || typeof node.stateKey !== "string" || !node.stateKey) {
        errors.push(`${path} toggleButton requires label (1..28) and stateKey.`);
      }
      break;
    }
    case "stepper": {
      const step = Number(node.step ?? 1);
      if (typeof node.counterKey !== "string" || !node.counterKey || !Number.isFinite(step) || step <= 0 || step > 10000) {
        errors.push(`${path} stepper requires counterKey and step in (0, 10000].`);
      }
      if (node.minValue !== undefined && node.maxValue !== undefined && Number(node.maxValue) <= Number(node.minValue)) {
        errors.push(`${path}.maxValue must be > minValue.`);
      }
      break;
    }
    case "quickAddRow": {
      const amts = Array.isArray(node.amounts) ? node.amounts : [];
      if (
        typeof node.counterKey !== "string" || !node.counterKey ||
        amts.length < 2 || amts.length > 4 ||
        amts.some((a) => !Number.isFinite(Number(a)) || Number(a) === 0 || Math.abs(Number(a)) > 10000)
      ) {
        errors.push(`${path} quickAddRow requires counterKey and 2..4 non-zero amounts.`);
      }
      break;
    }
    case "statePicker": {
      const opts = Array.isArray(node.options) ? node.options : [];
      if (
        typeof node.stateKey !== "string" || !node.stateKey ||
        opts.length < 2 || opts.length > 6 ||
        opts.some((o) => typeof o !== "string" || o.length < 1 || o.length > 20)
      ) {
        errors.push(`${path} statePicker requires stateKey and 2..6 options (1..20 chars).`);
      }
      break;
    }
    default:
      break;
  }

  childNodes(node).forEach((child, i) => {
    validateNode(child, allowedDomains, errors, `${path}.children[${i}]`);
  });
}

export function validateWidgetSpecObject(spec: unknown): string[] {
  const errors: string[] = [];
  if (!spec || typeof spec !== "object" || Array.isArray(spec)) {
    return ["spec must be a JSON object."];
  }
  const s = spec as Record<string, unknown>;

  if (s.schemaVersion !== undefined && s.schemaVersion !== 1) {
    errors.push(`Unsupported schemaVersion ${String(s.schemaVersion)}; expected 1.`);
  }
  if (typeof s.title !== "string" || s.title.trim().length === 0) {
    errors.push("spec.title is required (1..32 chars).");
  } else if (s.title.length > 32) {
    errors.push(`spec.title is ${s.title.length} chars; max 32.`);
  }
  if (s.surfaceTheme !== undefined && (typeof s.surfaceTheme !== "string" || !VALID_THEMES.has(s.surfaceTheme))) {
    errors.push(`spec.surfaceTheme '${String(s.surfaceTheme)}' is invalid.`);
  }
  if (s.accentColor !== undefined && (typeof s.accentColor !== "string" || !VALID_COLORS.has(s.accentColor))) {
    errors.push(`spec.accentColor '${String(s.accentColor)}' is invalid.`);
  }
  if (s.fontDesign !== undefined && (typeof s.fontDesign !== "string" || !VALID_FONTS.has(s.fontDesign))) {
    errors.push(`spec.fontDesign '${String(s.fontDesign)}' is invalid.`);
  }
  if (s.accessorySummary && typeof s.accessorySummary === "object") {
    const sum = s.accessorySummary as Record<string, unknown>;
    const t = typeof sum.title === "string" ? sum.title : "";
    if (!t || t.length > 40) {
      errors.push("spec.accessorySummary.title must be 1..40 chars.");
    }
    if (sum.sfSymbol !== undefined && (typeof sum.sfSymbol !== "string" || !SF_SYMBOL_RE.test(sum.sfSymbol))) {
      errors.push(`spec.accessorySummary.sfSymbol '${String(sum.sfSymbol)}' is invalid.`);
    }
  }
  if (!s.rootNode || typeof s.rootNode !== "object" || Array.isArray(s.rootNode)) {
    errors.push("spec.rootNode is required and must be a WidgetNode object.");
    return errors;
  }

  const root = s.rootNode as Record<string, unknown>;
  const depth = treeDepth(root);
  if (depth > MAX_DEPTH) errors.push(`Widget tree depth ${depth} exceeds max ${MAX_DEPTH}.`);
  const count = nodeCount(root);
  if (count > MAX_NODES) errors.push(`Widget node count ${count} exceeds max ${MAX_NODES}.`);

  const allowedDomains = new Set<string>();
  if (Array.isArray(s.allowedDomains)) {
    for (const d of s.allowedDomains) {
      if (typeof d === "string" && d.trim()) allowedDomains.add(d.trim().toLowerCase());
    }
  }

  validateNode(root, allowedDomains, errors, "rootNode");
  return errors;
}
