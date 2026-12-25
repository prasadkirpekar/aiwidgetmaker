import { THEME_SWATCHES } from "../../themes";
import type { ColorToken, Family, Spec, ThemeToken, WidgetNode } from "../schema";
import type { CompileError, CompileWarning } from "./types";

const REFERENCE_HEIGHT: Record<Family, number> = {
  small: 158,
  medium: 158,
  large: 345,
};

const RICH_LARGE_NODES = new Set([
  "barChart",
  "sparkline",
  "heatmap",
  "checklist",
  "miniCalendar",
  "weekStrip",
  "bulletList",
  "dotMatrix",
  "stackedBar",
  "mapSnapshot",
  "image",
  "shape",
  "path",
]);

const LOW_CONTRAST_PAIRS: Partial<Record<ThemeToken, Set<ColorToken>>> = {
  emerald: new Set(["green", "teal", "cyan"]),
  teal: new Set(["cyan"]),
  sky: new Set(["blue", "cyan"]),
  lime: new Set(["yellow", "lime"]),
  cobalt: new Set(["blue", "indigo"]),
  berry: new Set(["pink", "red"]),
  amber: new Set(["orange", "yellow", "amber"]),
};

function parseHexRGB(hex: string): [number, number, number] | null {
  const m = /^#([0-9A-Fa-f]{6})$/.exec(hex.trim());
  if (!m) return null;
  const n = parseInt(m[1], 16);
  return [(n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff];
}

function relativeLuminance(rgb: [number, number, number]): number {
  const ch = rgb.map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
}

function contrastRatio(hexA: string, hexB: string): number | null {
  const a = parseHexRGB(hexA);
  const b = parseHexRGB(hexB);
  if (!a || !b) return null;
  const l1 = relativeLuminance(a);
  const l2 = relativeLuminance(b);
  const hi = Math.max(l1, l2);
  const lo = Math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

function isVisibleIn(node: WidgetNode, family: Family): boolean {
  if (!node.showIn || node.showIn.length === 0) return true;
  return node.showIn.includes(family);
}

function collectShowInFamilies(spec: Spec): Set<Family> {
  const out = new Set<Family>([spec.family]);
  const walk = (node: WidgetNode): void => {
    if (Array.isArray(node.showIn)) {
      for (const f of node.showIn) {
        if (f === "small" || f === "medium" || f === "large") out.add(f);
      }
    }
    if (node.type === "when") {
      walk(node.show as WidgetNode);
      if (node.otherwise) walk(node.otherwise as WidgetNode);
      return;
    }
    if (Array.isArray(node.children)) {
      for (const c of node.children as WidgetNode[]) walk(c);
    }
  };
  for (const node of Object.values(spec.layout.slots)) {
    if (node) walk(node);
  }
  return out;
}

function containsInteractive(node: WidgetNode, family: Family): boolean {
  if (!isVisibleIn(node, family)) return false;
  if (node.action) return true;
  switch (node.type) {
    case "actionButton":
    case "toggleButton":
    case "stepper":
    case "quickAddRow":
    case "statePicker":
      return true;
    case "vStack":
    case "hStack":
    case "zStack":
    case "grid":
      return ((node.children as WidgetNode[]) ?? []).some((c) => containsInteractive(c, family));
    case "when":
      return (
        containsInteractive(node.show as WidgetNode, family) ||
        (node.otherwise ? containsInteractive(node.otherwise as WidgetNode, family) : false)
      );
    default:
      return false;
  }
}

function containerExtraPadding(node: WidgetNode): number {
  if (typeof node.padding === "number") return node.padding * 2;
  if (node.surface || node.background) return 14;
  return 0;
}

function estimateNodeHeight(node: WidgetNode, family: Family, depth = 0): number {
  if (depth > 8 || !isVisibleIn(node, family)) return 0;
  const isShort = family === "small" || family === "medium";

  switch (node.type) {
    case "when":
      return Math.max(
        estimateNodeHeight(node.show as WidgetNode, family, depth + 1),
        node.otherwise ? estimateNodeHeight(node.otherwise as WidgetNode, family, depth + 1) : 0
      );
    case "vStack": {
      const rawSpacing = typeof node.spacing === "number" ? node.spacing : 8;
      const gap = family === "small" ? Math.min(rawSpacing, 5) : isShort ? Math.min(rawSpacing, 6) : rawSpacing;
      const visible = ((node.children as WidgetNode[]) ?? []).filter(
        (c) => c.type !== "spacer" && isVisibleIn(c, family)
      );
      const sum = visible.reduce((acc, c) => acc + estimateNodeHeight(c, family, depth + 1), 0);
      const pad = containerExtraPadding(node);
      return sum + Math.max(0, visible.length - 1) * gap + pad;
    }
    case "hStack":
    case "zStack": {
      const pad = containerExtraPadding(node);
      const kids = ((node.children as WidgetNode[]) ?? []).map((c) => estimateNodeHeight(c, family, depth + 1));
      return (kids.length > 0 ? Math.max(...kids) : 0) + pad;
    }
    case "grid": {
      const cols = Math.max(1, typeof node.columns === "number" ? node.columns : 2);
      const spacing = typeof node.spacing === "number" ? node.spacing : 6;
      const visible = ((node.children as WidgetNode[]) ?? []).filter((c) => isVisibleIn(c, family));
      const rows = Math.ceil(visible.length / cols);
      const maxChild = visible.length > 0 ? Math.max(...visible.map((c) => estimateNodeHeight(c, family, depth + 1))) : 28;
      const pad = containerExtraPadding(node);
      return rows * maxChild + Math.max(0, rows - 1) * spacing + pad;
    }
    case "spacer":
      return 0;
    case "divider":
      return 1;
    case "shape":
      return typeof node.height === "number" ? node.height : typeof node.width === "number" ? node.width : 28;
    case "path":
      return typeof node.height === "number" ? node.height : 48;
    case "text": {
      const explicitSize = typeof node.size === "number" ? node.size : null;
      const lineH = explicitSize
        ? Math.ceil(explicitSize * 1.18)
        : node.style === "metric"
          ? family === "small"
            ? 26
            : 32
          : node.style === "headline"
            ? 20
            : node.style === "body"
              ? 16
              : node.style === "caption"
                ? 14
                : 13;
      const maxLines = typeof node.maxLines === "number" ? node.maxLines : 1;
      const lines = family === "small" ? 1 : Math.min(2, maxLines);
      return lineH * lines;
    }
    case "badge":
    case "deltaBadge":
      return 22;
    case "icon": {
      const pts = typeof node.size === "number" ? node.size : 15;
      return node.chip ? pts + (family === "small" ? 8 : 12) : pts;
    }
    case "progressBar":
      return typeof node.label === "string" && node.label.length > 0 ? 26 : 8;
    case "progressRing":
      return family === "small" ? 48 : family === "medium" ? 60 : 68;
    case "barChart":
      return isShort ? (node.labels ? 50 : 36) : node.labels ? 96 : 78;
    case "sparkline":
      return typeof node.height === "number" ? node.height : family === "large" ? 56 : 38;
    case "gauge":
      return (node.style ?? "arc") === "arc"
        ? family === "small"
          ? 48
          : 62
        : typeof node.label === "string" && node.label.length > 0
          ? 28
          : 10;
    case "activityRings":
      return typeof node.size === "number" ? node.size : family === "small" ? 54 : 74;
    case "heatmap": {
      if (isShort) return 44;
      const cols = Math.max(3, typeof node.columns === "number" ? node.columns : 7);
      const rows = 6;
      const cellH = Math.max(12, Math.min(16, 96 / cols));
      return rows * cellH + (rows - 1) * 5;
    }
    case "stackedBar": {
      const h = typeof node.height === "number" ? node.height : 10;
      return h + (node.legend && family !== "small" ? (isShort ? 18 : 20) : 0);
    }
    case "dotMatrix": {
      const dots = typeof node.dots === "number" ? node.dots : 4;
      return dots <= 8 ? 12 : Math.ceil(dots / 7) * 12;
    }
    case "weekStrip":
      return 44;
    case "miniCalendar":
      return family === "small" ? 44 : family === "medium" ? 65 : 132;
    case "checklist":
      return family === "small" ? 0 : family === "large" ? 140 : 46;
    case "bulletList":
      return family === "small" ? 30 : 48;
    case "scoreGrid":
      return 58;
    case "actionButton":
      if (family === "small") return 28;
      if (node.tone === "undoPill" && isShort) return 28;
      return node.tone === "primary" && family === "large" ? 40 : 34;
    case "toggleButton":
      return 36;
    case "stepper":
      return 28;
    case "quickAddRow":
      return isShort ? 30 : 32;
    case "statePicker":
      return 30;
    case "relativeDate":
      return 22;
    case "qrCode":
      return typeof node.size === "number" ? node.size : family === "small" ? 72 : 92;
    case "mapSnapshot":
      return typeof node.height === "number" ? node.height : family === "small" ? 72 : 96;
    case "image":
      return typeof node.height === "number" ? node.height : 80;
    default:
      return 20;
  }
}

export function estimateLayoutHeight(spec: Spec, family: Family): number {
  const { shell, slots } = spec.layout;
  if (shell === "stack") {
    return estimateNodeHeight(slots.primary, family);
  }

  if (family === "medium" && shell === "splitRing" && slots.secondary) {
    const left: number[] = [];
    if (slots.header) left.push(estimateNodeHeight(slots.header, family));
    left.push(estimateNodeHeight(slots.primary, family));
    if (slots.actions) {
      left.push(estimateNodeHeight(slots.actions, family));
    } else if (slots.header && !containsInteractive(slots.header, family) && slots.footer) {
      left.push(estimateNodeHeight(slots.footer, family));
    }
    const leftH = left.reduce((a, b) => a + b, 0) + Math.max(0, left.length - 1) * 5;
    const rightH = Math.max(82, estimateNodeHeight(slots.secondary, family));
    return Math.max(leftH, rightH);
  }

  const gap = family === "large" ? 14 : family === "small" ? 6 : shell === "chartCard" ? 6 : 7;
  const parts: number[] = [];
  if (slots.header) parts.push(estimateNodeHeight(slots.header, family));

  if (family === "medium" && shell === "heroMetric") {
    if (slots.secondary) {
      let leftH = estimateNodeHeight(slots.primary, family);
      if (slots.actions) leftH += 6 + estimateNodeHeight(slots.actions, family);
      parts.push(Math.max(leftH, estimateNodeHeight(slots.secondary, family)));
    } else if (slots.actions) {
      parts.push(
        Math.max(
          estimateNodeHeight(slots.primary, family),
          estimateNodeHeight(slots.actions, family)
        )
      );
    } else {
      parts.push(estimateNodeHeight(slots.primary, family));
    }
    return parts.reduce((a, b) => a + b, 0) + Math.max(0, parts.length - 1) * 6;
  }

  if (family === "medium" && slots.secondary && shell !== "checklistCard" && shell !== "chartCard") {
    parts.push(
      Math.max(
        estimateNodeHeight(slots.primary, family),
        estimateNodeHeight(slots.secondary, family)
      )
    );
  } else if (family === "medium" && shell === "chartCard") {
    if (slots.actions) {
      parts.push(
        Math.max(
          estimateNodeHeight(slots.primary, family),
          estimateNodeHeight(slots.actions, family)
        )
      );
    } else {
      parts.push(estimateNodeHeight(slots.primary, family));
    }
    if (slots.secondary) parts.push(estimateNodeHeight(slots.secondary, family));
    return parts.reduce((a, b) => a + b, 0) + Math.max(0, parts.length - 1) * gap;
  } else {
    parts.push(estimateNodeHeight(slots.primary, family));
    if (family !== "small" && slots.secondary) {
      parts.push(estimateNodeHeight(slots.secondary, family));
    }
  }

  if (slots.actions) parts.push(estimateNodeHeight(slots.actions, family));
  const showFooter =
    Boolean(slots.footer) &&
    family !== "small" &&
    !(family === "medium" && (shell === "splitRing" || shell === "chartCard" || shell === "checklistCard"));
  if (showFooter && slots.footer) parts.push(estimateNodeHeight(slots.footer, family));

  return parts.reduce((a, b) => a + b, 0) + Math.max(0, parts.length - 1) * gap;
}

function buildRowBreakdown(spec: Spec, family: Family): string {
  const { shell, slots } = spec.layout;
  if (shell === "stack" && slots.primary.type === "vStack" && Array.isArray(slots.primary.children)) {
    const kids = (slots.primary.children as WidgetNode[]).filter((c) => c.type !== "spacer" && isVisibleIn(c, family));
    if (kids.length > 0) {
      return kids
        .map((c, idx) => `row${idx}(${c.type})=${Math.round(estimateNodeHeight(c, family))}pt`)
        .join(", ");
    }
  }
  return Object.entries(slots)
    .filter(([, node]) => Boolean(node))
    .map(([name, node]) => `${name}=${Math.round(estimateNodeHeight(node!, family))}pt`)
    .join(", ");
}

function validateFamilyLayout(
  spec: Spec,
  family: Family,
  isPrimaryFamily: boolean,
  errors: CompileError[],
  warnings: CompileWarning[]
): void {
  const { shell, slots } = spec.layout;

  // Height budget check
  const padV = family === "small" ? 14 : 16;
  const maxH = REFERENCE_HEIGHT[family] - padV * 2;
  const estH = estimateLayoutHeight(spec, family);

  let surfaceCount = 0;
  const countSurfaces = (node: WidgetNode): void => {
    if (!isVisibleIn(node, family)) return;
    if ((node.type === "vStack" || node.type === "hStack" || node.type === "zStack") && (node.surface || node.background)) {
      surfaceCount++;
    }
    if (node.type === "when") {
      countSurfaces(node.show as WidgetNode);
      if (node.otherwise) countSurfaces(node.otherwise as WidgetNode);
      return;
    }
    if (Array.isArray(node.children)) {
      for (const c of node.children as WidgetNode[]) countSurfaces(c);
    }
  };
  for (const node of Object.values(slots)) {
    if (node) countSurfaces(node);
  }

  if (estH - maxH > 4) {
    const overflowPts = Math.ceil(estH - maxH);
    let hasOversizedImage = false;
    const checkOversizedImage = (node: WidgetNode): void => {
      if (!isVisibleIn(node, family)) return;
      if (node.type === "image" && typeof node.height === "number" && node.height > maxH) {
        hasOversizedImage = true;
      }
      if (node.type === "when") {
        checkOversizedImage(node.show as WidgetNode);
        if (node.otherwise) checkOversizedImage(node.otherwise as WidgetNode);
        return;
      }
      if (Array.isArray(node.children)) {
        for (const c of node.children as WidgetNode[]) checkOversizedImage(c);
      }
    };
    for (const node of Object.values(slots)) {
      if (node) checkOversizedImage(node);
    }
    const imageHint = hasOversizedImage
      ? "Shrink image.height to <= 120 in medium/small. "
      : "";
    const breakdown = buildRowBreakdown(spec, family);
    const surfaceHint =
      surfaceCount >= 2
        ? `Found ${surfaceCount} boxed containers (+${surfaceCount * 14}pt padding) — remove surface/background on outer stacks. `
        : "";
    const shellHint =
      shell !== "splitRing"
        ? "Consider splitRing for horizontal 2-column layout, "
        : "Keep left column compact (maxLines: 1, icon size <= 13, no surface wrappers), ";
    const sizeScope = isPrimaryFamily ? family : `showIn '${family}'`;
    errors.push({
      path: "layout",
      code: "layout_overflow",
      message: `Estimated content height ~${Math.round(estH)}pt exceeds ${sizeScope} budget (${maxH}pt) by ${overflowPts}pt [${breakdown}].`,
      hint: `Remove at least ${overflowPts}pt. ${imageHint}${surfaceHint}${shellHint}shrink rings/charts, remove a row, or choose a larger family.`,
    });
  }

  // Walk visible nodes for hard family rules & stylistic warnings
  let nodeCount = 0;
  let hasRichLarge = false;
  const progressValueKeys: string[] = [];

  function walk(node: WidgetNode, path: string): void {
    if (!isVisibleIn(node, family)) return;
    if (node.type !== "spacer" && node.type !== "divider") nodeCount++;

    if (RICH_LARGE_NODES.has(node.type)) hasRichLarge = true;

    if (family === "small") {
      if (node.type === "checklist" || node.type === "quickAddRow" || node.type === "bulletList") {
        errors.push({
          path,
          code: "layout_rule",
          message: `Node '${node.type}' is not allowed in small widgets (~158x158).`,
          hint: isPrimaryFamily
            ? "Switch family to 'medium' or remove this node."
            : "Remove 'small' from this node's showIn array.",
        });
      } else if (node.type === "stepper" && typeof node.label === "string" && node.label.length > 0) {
        errors.push({
          path,
          code: "layout_rule",
          message: "Labeled stepper is too wide for small widgets.",
          hint: "Omit stepper.label or restrict showIn to ['medium', 'large'].",
        });
      } else if (node.type === "barChart" && (typeof node.maxBars === "number" ? node.maxBars : 7) > 5) {
        errors.push({
          path,
          code: "layout_rule",
          message: "barChart with >5 bars is too dense for small widgets.",
          hint: "Set maxBars <= 5 or restrict showIn to ['medium', 'large'].",
        });
      } else if (node.type === "text" && typeof node.size === "number" && node.size > 44) {
        errors.push({
          path: `${path}.size`,
          code: "layout_rule",
          message: `Text size ${node.size}pt is too large for small widgets (max 44pt).`,
          hint: "Reduce text.size to <= 44pt for small widgets.",
        });
      }
    }

    if (family === "medium" && node.type === "activityRings") {
      const sz = typeof node.size === "number" ? node.size : 74;
      if (sz > 90) {
        errors.push({
          path: `${path}.size`,
          code: "layout_overflow",
          message: `activityRings size ${sz}pt is too tall for medium widgets.`,
          hint: "Set size <= 76 and pair horizontally with labels.",
        });
      }
    }

    if (isPrimaryFamily) {
      if (node.type === "progressBar" || node.type === "progressRing") {
        progressValueKeys.push(String(node.value));
      }

      if (node.type === "quickAddRow") {
        const amounts = (node.amounts as number[]) ?? [];
        if (amounts.length > 3) {
          warnings.push({
            path: `${path}.amounts`,
            code: "layout_density",
            message: "quickAddRow has >3 buttons; consider trimming to 2-3 amounts.",
          });
        }
      }
    }

    if (node.type === "when") {
      walk(node.show as WidgetNode, `${path}.show`);
      if (node.otherwise) walk(node.otherwise as WidgetNode, `${path}.otherwise`);
      return;
    }

    if (Array.isArray(node.children)) {
      const kids = node.children as WidgetNode[];
      for (let i = 0; i < kids.length; i++) walk(kids[i], `${path}.children[${i}]`);
    }
  }

  for (const [slotName, node] of Object.entries(slots)) {
    if (node) walk(node, `layout.slots.${slotName}`);
  }

  if (family === "small" && nodeCount > 9) {
    errors.push({
      path: "layout",
      code: "layout_rule",
      message: `Small widget has ${nodeCount} nodes (max 9).`,
      hint: "Keep small widgets to <= 3 compact rows, or switch family to 'medium'.",
    });
  }

  if (isPrimaryFamily && family === "large" && !hasRichLarge) {
    warnings.push({
      path: "layout",
      code: "large_sparse",
      message: "Large widget lacks a rich band (chart, checklist, calendar, heatmap, or media).",
    });
  }

  if (isPrimaryFamily) {
    const counts = new Map<string, number>();
    for (const k of progressValueKeys) counts.set(k, (counts.get(k) ?? 0) + 1);
    for (const [k, c] of counts) {
      if (c >= 2) {
        warnings.push({
          path: "layout",
          code: "redundant_progress",
          message: `Multiple progress indicators track '${k}'. Prefer either progressRing or progressBar.`,
        });
      }
    }
  }
}

export function checkLayoutFit(spec: Spec): {
  errors: CompileError[];
  warnings: CompileWarning[];
} {
  const errors: CompileError[] = [];
  const warnings: CompileWarning[] = [];
  const { shell, slots } = spec.layout;

  // 1. Shell slot rules: stack allows ONLY slots.primary
  if (shell === "stack") {
    for (const extra of ["header", "secondary", "actions", "footer"] as const) {
      if (slots[extra] !== undefined) {
        errors.push({
          path: `layout.slots.${extra}`,
          code: "layout_rule",
          message: `Shell 'stack' allows only slots.primary; found extra slot '${extra}'.`,
          hint: "Move everything into slots.primary or pick a shell like heroMetric/splitRing/chartCard.",
        });
      }
    }
  }

  // 2. Validate spec.family AND every alternate family explicitly referenced via showIn
  const familiesToCheck = collectShowInFamilies(spec);
  for (const fam of familiesToCheck) {
    validateFamilyLayout(spec, fam, fam === spec.family, errors, warnings);
  }

  // 3. Contrast warnings (semantic theme pairs + custom hex WCAG luminance checks)
  const accent = spec.style.custom?.accent ?? spec.style.accent;
  const bgHex =
    spec.style.custom?.bgStops?.[0] ??
    spec.style.custom?.bg ??
    THEME_SWATCHES[spec.style.theme]?.bg;
  const inkHex = spec.style.custom?.ink ?? THEME_SWATCHES[spec.style.theme]?.ink;

  if (accent) {
    if (accent.startsWith("#") && bgHex) {
      const ratio = contrastRatio(accent, bgHex);
      if (ratio !== null && ratio < 2.6) {
        warnings.push({
          path: "style.accent",
          code: "low_contrast",
          message: `Custom accent '${accent}' has low contrast (${ratio.toFixed(1)}:1) against background '${bgHex}'.`,
        });
      }
    } else if (!accent.startsWith("#") && LOW_CONTRAST_PAIRS[spec.style.theme]?.has(accent as ColorToken)) {
      warnings.push({
        path: "style.accent",
        code: "low_contrast",
        message: `Accent '${accent}' has low contrast on theme '${spec.style.theme}'.`,
      });
    }
  }

  if (spec.style.custom?.ink && bgHex) {
    const ratio = contrastRatio(spec.style.custom.ink, bgHex);
    if (ratio !== null && ratio < 4.0) {
      warnings.push({
        path: "style.custom.ink",
        code: "low_contrast",
        message: `Custom ink '${inkHex}' has low contrast (${ratio.toFixed(1)}:1) against background '${bgHex}'.`,
      });
    }
  }

  return { errors, warnings };
}
