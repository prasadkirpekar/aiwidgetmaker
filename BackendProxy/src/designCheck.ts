// Deterministic design-taste & layout-ratio checks (0 AI calls, <1ms).
// Powers BOTH get_widget_schema.sizeProfiles and create_widget/update_widget soft warnings.

export const SIZE_PROFILES = {
  small: {
    width: 158,
    height: 158,
    aspectRatio: "1:1 (compact square)",
    usablePt: "132x132",
    maxRows: 3,
    bestFor: "Single focus: icon + kicker + 1 hero metric, countdown, or ring/gauge.",
    avoid: ["quickAddRow", "checklist", "bulletList", "stepper with label", "barChart > 5 bars"],
  },
  medium: {
    width: 338,
    height: 158,
    aspectRatio: "2.1:1 (wide and short horizontal)",
    usablePt: "312x132",
    maxRows: 3,
    bestFor: "Header + horizontal split (metric left, ring/sparkline right) + optional 1 short button row.",
    avoid: ["tall stacked sections", "instructional prose", "quickAddRow > 3 buttons", "activityRings > 76pt"],
  },
  large: {
    width: 338,
    height: 345,
    aspectRatio: "1:1 (tall full square)",
    usablePt: "306x313",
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

export function checkCriticalDesignIssues(
  spec: Record<string, unknown>,
  snapshot: Record<string, unknown>
): string[] {
  const critical: string[] = [];
  const family = String(spec.preferredFamily || "medium");
  const numbers = (snapshot.numbers && typeof snapshot.numbers === "object" ? snapshot.numbers : {}) as Record<string, unknown>;
  const numberArrays = (snapshot.numberArrays && typeof snapshot.numberArrays === "object" ? snapshot.numberArrays : {}) as Record<string, unknown>;
  const checklists = (snapshot.checklists && typeof snapshot.checklists === "object" ? snapshot.checklists : {}) as Record<string, unknown>;
  const computed = (spec.computed && typeof spec.computed === "object" ? spec.computed : {}) as Record<string, unknown>;

  const roots: Record<string, unknown>[] = [];
  if (spec.layout && spec.layout !== "custom" && spec.slots && typeof spec.slots === "object") {
    for (const v of Object.values(spec.slots as Record<string, unknown>)) {
      if (v && typeof v === "object" && !Array.isArray(v)) roots.push(v as Record<string, unknown>);
    }
  } else if (spec.rootNode && typeof spec.rootNode === "object") {
    roots.push(spec.rootNode as Record<string, unknown>);
  }
  if (roots.length === 0) return critical;

  const components = spec.components && typeof spec.components === "object" && !Array.isArray(spec.components)
    ? spec.components as Record<string, unknown>
    : {};

  let nodeCount = 0;
  let hasRichLarge = false;
  let hasCounter = false;
  const staticTexts: string[] = [];
  const smallAvoid = new Set<string>();

  for (const r of roots) {
    const expanded = expandComponents(r, components);
    walk(expanded, (n) => {
      nodeCount += 1;
      const t = String(n.type || "");
      if (RICH_LARGE_NODES.has(t)) hasRichLarge = true;
      if (t === "quickAddRow" || t === "stepper" || t === "scoreGrid") hasCounter = true;
      if (t === "actionButton" && (n.action as Record<string, unknown> | undefined)?.type === "incrementCounter") hasCounter = true;
      if (family === "small") {
        if (t === "quickAddRow" || t === "checklist" || t === "bulletList") smallAvoid.add(t);
        if (t === "stepper" && n.label) smallAvoid.add("labeled stepper");
        if (t === "barChart" && Number(n.maxBars || 6) > 5) smallAvoid.add("barChart > 5 bars");
      }
      if (t === "text" && typeof n.content === "string" && !n.bindKey && !n.content.includes("{")) {
        staticTexts.push(n.content);
      }
      if (t === "activityRings" && family === "medium" && Number(n.size || 74) > 90) {
        critical.push(`activityRings size ${String(n.size)}pt exceeds medium height (132pt usable). Set size <= 74.`);
      }
      if ((t === "barChart" || t === "sparkline" || t === "heatmap") && typeof n.valuesBindKey === "string") {
        const arr = numberArrays[n.valuesBindKey];
        if (!Array.isArray(arr) || arr.length < 2) {
          critical.push(`${t} '${n.valuesBindKey}' needs >= 2 numbers in initialSnapshot.numberArrays.`);
        }
      }
      if (t === "checklist" && typeof n.itemsBindKey === "string") {
        const arr = checklists[n.itemsBindKey];
        if (!Array.isArray(arr) || arr.length === 0) {
          critical.push(`checklist '${n.itemsBindKey}' needs items in initialSnapshot.checklists.`);
        }
      }
      if ((t === "progressRing" || t === "progressBar") && typeof n.valueBindKey === "string" && typeof n.goalBindKey === "string") {
        const hasV = numbers[n.valueBindKey] !== undefined || computed[n.valueBindKey] !== undefined;
        const hasG = (numbers[n.goalBindKey] !== undefined && Number(numbers[n.goalBindKey]) > 0) || computed[n.goalBindKey] !== undefined;
        if (!hasV || !hasG) {
          critical.push(`${t} requires numeric '${n.valueBindKey}' and '${n.goalBindKey}' (>0) in initialSnapshot or computed.`);
        }
      }
    });
  }

  for (const [k, expr] of Object.entries(computed)) {
    if (expr && typeof expr === "object" && (expr as Record<string, unknown>).op === "countWhere") {
      const args = (expr as Record<string, unknown>).args;
      const first = Array.isArray(args) ? args[0] : null;
      const target = first && typeof first === "object" ? (first as Record<string, unknown>).$bind : null;
      if (typeof target !== "string" || !checklists[target]) {
        critical.push(`computed '${k}' countWhere must target a checklist in initialSnapshot.checklists.`);
      }
    }
  }

  if (family === "small" && (smallAvoid.size > 0 || nodeCount > 9)) {
    critical.push(`Small widget (158×158) is too dense (${smallAvoid.size > 0 ? Array.from(smallAvoid).join(", ") : `${nodeCount} nodes`}).`);
  }
  if (family === "large" && !hasRichLarge) {
    critical.push("Large widget (338×345) is sparse — add a second band (chart, checklist, heatmap, calendar) or switch preferredFamily to 'medium'.");
  }
  if (hasCounter) {
    const stale = staticTexts.find((s) => /(\d+%|\b(left|remaining|to go)\b)/i.test(s));
    if (stale) critical.push(`Static label "${stale.slice(0, 36)}" won't update on tap — use spec.computed + {placeholder}.`);
  }
  if (family === "medium" && roots.length === 1 && roots[0].type === "vStack") {
    const estH = estimateNodeHeight(expandComponents(roots[0], components));
    if (estH > 136) {
      critical.push(`Medium widget height ~${Math.round(estH)}pt exceeds 132pt usable height. Combine horizontally or remove a row.`);
    }
  }
  return critical.slice(0, 6);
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
