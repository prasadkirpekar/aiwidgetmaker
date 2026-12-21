// Deterministic design-taste & layout-ratio checks (0 AI calls, <1ms).
// Powers BOTH get_widget_schema.sizeProfiles and create_widget/update_widget soft warnings.

export const SIZE_PROFILES = {
  small: {
    width: 170,
    height: 170,
    aspectRatio: "1:1 (compact square)",
    usablePt: "146x146",
    maxRows: 3,
    bestFor: "Single focus: icon + kicker + 1 hero metric, countdown, or ring/gauge.",
    avoid: ["quickAddRow", "checklist", "bulletList", "stepper with label", "barChart > 5 bars"],
  },
  medium: {
    width: 360,
    height: 170,
    aspectRatio: "2.1:1 (wide and short horizontal)",
    usablePt: "332x142",
    maxRows: 4,
    bestFor: "Header + horizontal split (metric left, ring/sparkline right) + optional 1 short button row.",
    avoid: ["tall stacked sections", "instructional prose", "quickAddRow > 3 buttons"],
  },
  large: {
    width: 360,
    height: 360,
    aspectRatio: "1:1 (tall full square)",
    usablePt: "328x328",
    maxRows: 6,
    bestFor: "Two clear bands: top hero tracker/metric + bottom 7-day barChart, sparkline, checklist, heatmap, or calendar.",
    avoid: ["sparse single-purpose trackers (use medium instead!)"],
  },
} as const;

const RICH_LARGE_NODES = new Set([
  "barChart", "sparkline", "heatmap", "checklist", "miniCalendar",
  "weekStrip", "bulletList", "dotMatrix", "stackedBar", "mapSnapshot", "image",
]);

const INSTRUCTION_RE = /\b(tap (a|an|the|to|any)|press (to|the)|whenever you|starts at zero|track (today'?s|your)|click (here|to)|use this widget)\b/i;

const LOW_CONTRAST_ACCENTS: Record<string, Set<string>> = {
  emerald: new Set(["cyan", "teal", "green"]),
  teal: new Set(["cyan", "emerald"]),
  sky: new Set(["blue", "cyan"]),
  lime: new Set(["yellow", "green"]),
  cobalt: new Set(["indigo", "blue", "purple"]),
  berry: new Set(["pink", "red"]),
  amber: new Set(["orange", "yellow"]),
};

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
  if (node.show && typeof node.show === "object" && !Array.isArray(node.show)) {
    out.push(node.show as Record<string, unknown>);
  }
  if (node.otherwise && typeof node.otherwise === "object" && !Array.isArray(node.otherwise)) {
    out.push(node.otherwise as Record<string, unknown>);
  }
  return out;
}

function expandComponents(
  node: Record<string, unknown>,
  components: Record<string, unknown>,
  stack: string[] = [],
  budget = { remaining: 160 }
): Record<string, unknown> {
  if (budget.remaining-- <= 0) return {};
  if (node.type === "component") {
    const name = typeof node.name === "string" ? node.name : "";
    const definition = components[name];
    if (!definition || typeof definition !== "object" || Array.isArray(definition) || stack.includes(name)) return {};
    return expandComponents(definition as Record<string, unknown>, components, [...stack, name], budget);
  }
  const expanded: Record<string, unknown> = { ...node };
  if (Array.isArray(node.children)) {
    expanded.children = node.children.map((child) =>
      child && typeof child === "object" && !Array.isArray(child)
        ? expandComponents(child as Record<string, unknown>, components, stack, budget)
        : child
    );
  }
  for (const field of ["child", "show", "otherwise"]) {
    const child = node[field];
    if (child && typeof child === "object" && !Array.isArray(child)) {
      expanded[field] = expandComponents(child as Record<string, unknown>, components, stack, budget);
    }
  }
  return expanded;
}

function walk(node: Record<string, unknown>, fn: (n: Record<string, unknown>) => void): void {
  fn(node);
  for (const k of childNodes(node)) walk(k, fn);
}

function estimateNodeHeight(node: Record<string, unknown>): number {
  const t = String(node.type || "");
  if (t === "spacer") return 6;
  if (t === "divider") return 6;
  if (t === "icon") return Number(node.size || 15) + (node.chip ? 10 : 0);
  if (t === "text") {
    const s = String(node.style || node.textStyle || "body");
    if (s === "metric") return 34;
    if (s === "headline") return 22;
    if (s === "kicker" || s === "caption") return 15;
    return 18;
  }
  if (t === "progressRing" || t === "gauge" || t === "activityRings") return 62;
  if (t === "progressBar" || t === "stackedBar") return node.label ? 24 : 12;
  if (t === "barChart") return 56;
  if (t === "sparkline") return Number(node.height || 42);
  if (t === "quickAddRow" || t === "stepper" || t === "statePicker") return 28;
  if (t === "checklist" || t === "bulletList") return 56;
  if (t === "actionButton" || t === "toggleButton" || t === "badge" || t === "deltaBadge") return 22;
  if (t === "scoreGrid") return 58;
  if (t === "hStack") {
    const kids = childNodes(node);
    return kids.length ? Math.max(...kids.map(estimateNodeHeight)) : 18;
  }
  if (t === "vStack") {
    const kids = childNodes(node);
    const gap = Number(node.spacing ?? 7);
    return kids.reduce((a, k) => a + estimateNodeHeight(k), 0) + Math.max(0, kids.length - 1) * gap;
  }
  return 24;
}

export function checkDesignWarnings(
  spec: Record<string, unknown>,
  snapshot: Record<string, unknown>
): string[] {
  const rawRoot = spec.rootNode as Record<string, unknown> | undefined;
  if (!rawRoot || typeof rawRoot !== "object") return [];
  const components = spec.components && typeof spec.components === "object" && !Array.isArray(spec.components)
    ? spec.components as Record<string, unknown>
    : {};
  const root = expandComponents(rawRoot, components);

  const warnings: string[] = [];
  const family = String(spec.preferredFamily || "medium");
  const theme = String(spec.surfaceTheme || "");
  const accent = typeof spec.accentColor === "string" ? spec.accentColor : "";
  const numbers = (snapshot.numbers && typeof snapshot.numbers === "object"
    ? snapshot.numbers
    : {}) as Record<string, unknown>;

  let nodeCount = 0;
  let hasRichLarge = false;
  let hasCounterControl = false;
  let hasUndo = false;
  let hasWordy = false;
  let zeroRingWarned = false;
  let quickAddOverflow = false;
  const smallAvoidHits = new Set<string>();
  const numberMentions = new Map<string, number>();

  walk(root, (n) => {
    nodeCount += 1;
    const t = String(n.type || "");
    if (RICH_LARGE_NODES.has(t)) hasRichLarge = true;
    if (t === "quickAddRow" || t === "stepper" || t === "scoreGrid") hasCounterControl = true;
    if (n.action && typeof n.action === "object" && (n.action as Record<string, unknown>).type === "undoCounter") {
      hasUndo = true;
    }

    if (t === "quickAddRow" && Array.isArray(n.amounts) && n.amounts.length > 3) {
      quickAddOverflow = true;
    }

    if (family === "small") {
      if (t === "quickAddRow" || t === "checklist" || t === "bulletList") smallAvoidHits.add(t);
      if (t === "stepper" && n.label) smallAvoidHits.add("labeled stepper");
      if (t === "barChart" && Number(n.maxBars || 6) > 5) smallAvoidHits.add("barChart > 5 bars");
    }

    if ((t === "progressRing" || t === "progressBar") && !zeroRingWarned) {
      const k = typeof n.valueBindKey === "string" ? n.valueBindKey : "";
      if (k && numbers[k] !== undefined && Number(numbers[k]) === 0) {
        zeroRingWarned = true;
      }
    }

    if (t === "text" || t === "badge") {
      const raw = String(n.content ?? n.label ?? "").trim();
      if (raw && !n.bindKey) {
        const words = raw.split(/\s+/).filter(Boolean).length;
        if (!hasWordy && (words > 8 || INSTRUCTION_RE.test(raw))) {
          hasWordy = true;
          warnings.push(`Shorten or remove filler/instructional text ("${raw.slice(0, 48)}${raw.length > 48 ? "…" : ""}"). Widgets should be glanceable.`);
        }
        const numMatch = raw.match(/\b\d{1,3}(?:,\d{3})+\b|\b\d{3,}\b/g);
        if (numMatch) {
          for (const tok of new Set(numMatch)) {
            const norm = tok.replace(/,/g, "");
            numberMentions.set(norm, (numberMentions.get(norm) || 0) + 1);
          }
        }
      }
    }
  });

  if (family === "large" && !hasRichLarge) {
    warnings.push("Sparse large widget (1:1, 360×360): switch preferredFamily to 'medium' (2.1:1) OR add a second band (barChart, sparkline, checklist, heatmap, or weekStrip).");
  }
  if (family === "small" && (smallAvoidHits.size > 0 || nodeCount > 9)) {
    const reason = smallAvoidHits.size > 0 ? Array.from(smallAvoidHits).join(", ") : `${nodeCount} nodes`;
    warnings.push(`Small widget (1:1, 170×170) is too dense (${reason}). Keep <= 3 rows with 1 hero metric or ring, or switch to 'medium'.`);
  }
  if (family === "medium" && root.type === "vStack") {
    const estH = estimateNodeHeight(root);
    if (estH > 158) {
      warnings.push(`Medium widget is wide and short (2.1:1, ~142pt usable height). Estimated content height is ~${Math.round(estH)}pt — combine metric & ring side-by-side or remove a row.`);
    }
  }
  if (quickAddOverflow) {
    warnings.push("quickAddRow has more than 3 buttons — trim to 2–3 concise amounts for clean spacing.");
  }
  if (hasCounterControl && !hasUndo) {
    warnings.push("Interactive counter is missing an Undo pill (action.type: 'undoCounter') in the header.");
  }
  if (zeroRingWarned) {
    warnings.push("Sample progress starts at 0% — seed initialSnapshot at ~55–75% progress so the preview looks alive (unless user explicitly asked to start at zero).");
  }
  if (theme && accent && LOW_CONTRAST_ACCENTS[theme]?.has(accent)) {
    warnings.push(`Low contrast: '${accent}' accent blends into '${theme}' theme — try 'ink', 'mint', 'lime', or 'amber' for stronger contrast.`);
  }
  for (const [num, count] of numberMentions) {
    if (count >= 2) {
      warnings.push(`Repeated value '${num}' appears in ${count} static labels — state the goal once.`);
      break;
    }
  }

  return warnings.slice(0, 5);
}
