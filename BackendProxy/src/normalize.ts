// Server-side auto-normalizer for LLM-generated WidgetSpec JSON.
// Fixes common minor quirks before returning to iOS or caching in D1.

const VALID_THEMES = new Set([
  "adaptive", "obsidian", "slate", "cream", "cobalt", "berry",
  "lime", "teal", "sky", "amber", "plum", "emerald",
]);
const VALID_COLORS = new Set([
  "ink", "muted", "accent", "blue", "indigo", "purple", "pink", "coral",
  "red", "orange", "amber", "yellow", "lime", "green", "mint", "teal", "cyan",
]);
const VALID_FONTS = new Set([
  "system", "rounded", "serif", "monospaced", "avenirNext", "futura",
  "georgia", "helveticaNeue", "americanTypewriter", "menlo", "copperplate", "optima",
]);
const VALID_BORDERS = new Set(["none", "thin", "bold", "inset", "glow"]);
const VALID_PATTERNS = new Set(["none", "dots", "grid", "stripes"]);
const VALID_GRADIENTS = new Set(["vertical", "diagonal", "horizontal", "radial"]);
const VALID_FAMILIES = new Set(["small", "medium", "large"]);
const VALID_SCALES = new Set(["normal", "large"]);
const VALID_CADENCES = new Set(["autoIOS", "hourly", "manualTap", "whenUnlocked"]);

const CALENDAR_PROMPT_RE =
  /\b(calendar|meeting|meetings|event|events|schedule|agenda|reminder|reminders|appointment|standup|sync|call|brief|todo|to-do|tasks?)\b/i;

function stripCodeFences(raw: string): string {
  let s = raw.trim();
  if (s.startsWith("```")) {
    s = s.replace(/^```[a-zA-Z]*\s*/, "").replace(/\s*```$/, "").trim();
  }
  return s;
}

function normalizeHttpsUrl(rawUrl: string): { url: string; host: string } | null {
  let url = rawUrl.trim();
  if (!url) return null;
  if (/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//.test(url)) {
    url = url.replace(/^[a-zA-Z][a-zA-Z0-9+.-]*:\/\//, "https://");
  } else {
    url = `https://${url.replace(/^\/+/, "")}`;
  }
  try {
    const safeForParse = url.replace(/\{[^}]+\}/g, "placeholder");
    const parsed = new URL(safeForParse);
    const host = parsed.hostname.toLowerCase();
    if (!host || !host.includes(".")) return null;
    return { url, host };
  } catch {
    return null;
  }
}

const LOW_CONTRAST_FIXES: Record<string, Record<string, string>> = {
  emerald: { emerald: "mint", green: "mint", teal: "mint", cyan: "ink" },
  teal: { teal: "ink", cyan: "ink", emerald: "ink" },
  sky: { sky: "ink", blue: "ink", cyan: "ink" },
  lime: { lime: "green", yellow: "green" },
  cobalt: { cobalt: "cyan", blue: "cyan", indigo: "cyan" },
  berry: { berry: "amber", red: "amber", pink: "amber" },
  amber: { amber: "ink", orange: "ink", yellow: "ink" },
  plum: { plum: "pink", purple: "amber" },
};
const COMPUTED_OP_ALIASES: Record<string, string> = {
  divide: "div",
  subtract: "sub",
  multiply: "mul",
  plus: "add",
  minus: "sub",
  sum: "add",
  avg: "div",
};
const VALID_COMPUTED_OPS = new Set([
  "add", "sub", "mul", "div", "min", "max", "round",
  "coalesce", "concat", "if", "length", "countWhere",
]);
const NUMERIC_COMPUTED_OPS = new Set(["add", "sub", "mul", "div", "min", "max", "round"]);
const BIND_KEY_RE = /^[A-Za-z0-9_.-]{1,80}$/;

function mergeDuplicateBucketKeysInRaw(raw: string): string {
  // Fixes D1 row #13 where the model emitted duplicate "strings":{...} keys inside initialSnapshot.
  const buckets = ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"];
  let s = raw;
  for (const b of buckets) {
    const re = new RegExp(`"${b}"\\s*:\\s*\\{([^{}]*)\\}`, "g");
    const matches = Array.from(s.matchAll(re));
    if (matches.length <= 1) continue;
    const mergedParts: string[] = [];
    for (const m of matches) {
      const inner = m[1].trim();
      if (inner) mergedParts.push(inner);
    }
    const merged = `"${b}":{${mergedParts.join(",")}}`;
    // Replace first with merged, remove subsequent occurrences (plus adjacent comma)
    let seen = 0;
    s = s.replace(re, () => {
      seen += 1;
      return seen === 1 ? merged : `"__dup_${b}_${seen}":null`;
    });
    s = s.replace(new RegExp(`,?\\s*"__dup_${b}_\\d+"\\s*:\\s*null\\s*,?`, "g"), (match) => {
      return match.startsWith(",") && match.endsWith(",") ? "," : "";
    });
  }
  return s;
}

function specHasCounterControl(spec: Record<string, unknown>): boolean {
  const has = (node: unknown): boolean => {
    if (!node || typeof node !== "object" || Array.isArray(node)) return false;
    const n = node as Record<string, unknown>;
    const t = String(n.type || "");
    if (t === "quickAddRow" || t === "stepper" || t === "scoreGrid") return true;
    if (t === "actionButton" && n.action && typeof n.action === "object" && (n.action as Record<string, unknown>).type === "incrementCounter") return true;
    if (Array.isArray(n.children) && n.children.some(has)) return true;
    return has(n.child) || has(n.show) || has(n.otherwise);
  };
  if (has(spec.rootNode)) return true;
  if (spec.slots && typeof spec.slots === "object") {
    for (const v of Object.values(spec.slots as Record<string, unknown>)) if (has(v)) return true;
  }
  if (spec.components && typeof spec.components === "object") {
    for (const v of Object.values(spec.components as Record<string, unknown>)) if (has(v)) return true;
  }
  return false;
}

function stripDeadUndo(node: unknown): unknown {
  if (!node || typeof node !== "object" || Array.isArray(node)) return node;
  const n = { ...(node as Record<string, unknown>) };
  if (n.type === "actionButton" && n.action && typeof n.action === "object" && (n.action as Record<string, unknown>).type === "undoCounter") {
    return null;
  }
  if (Array.isArray(n.children)) {
    n.children = n.children.map(stripDeadUndo).filter((c) => c !== null);
  }
  for (const k of ["child", "show", "otherwise"]) {
    if (n[k] && typeof n[k] === "object") {
      const kept = stripDeadUndo(n[k]);
      if (kept === null) delete n[k];
      else n[k] = kept;
    }
  }
  return n;
}

function unwrapExpr(val: unknown): Record<string, unknown> | null {
  if (!val || typeof val !== "object" || Array.isArray(val)) return null;
  const o = val as Record<string, unknown>;
  if (o.$expr && typeof o.$expr === "object" && !Array.isArray(o.$expr)) return o.$expr as Record<string, unknown>;
  if (typeof o.op === "string" && Array.isArray(o.args)) return o;
  return null;
}

function normalizeComputedExpr(
  raw: Record<string, unknown>,
  knownKeys: Set<string>,
  depth = 1
): Record<string, unknown> | null {
  if (depth > 6 || typeof raw.op !== "string" || !Array.isArray(raw.args)) {
    return null;
  }
  const op = COMPUTED_OP_ALIASES[raw.op.toLowerCase()] ?? raw.op;
  if (!VALID_COMPUTED_OPS.has(op)) return null;
  let args: unknown[] = raw.args;
  if (op === "add" || op === "mul") {
    const flat: unknown[] = [];
    for (const item of args) {
      const sub = unwrapExpr(item);
      if (sub && sub.op === op && Array.isArray(sub.args) && flat.length + sub.args.length <= 6) {
        flat.push(...sub.args);
      } else {
        flat.push(item);
      }
    }
    args = flat;
  }
  const outArgs: unknown[] = [];
  for (let i = 0; i < Math.min(6, args.length); i++) {
    const v = args[i];
    if (v === null || typeof v === "boolean") {
      outArgs.push(v);
    } else if (typeof v === "number") {
      outArgs.push(Number.isFinite(v) ? v : 0);
    } else if (typeof v === "string") {
      if ((op === "length" || op === "countWhere") && i === 0 && BIND_KEY_RE.test(v)) {
        outArgs.push({ $bind: v });
      } else if (op === "countWhere" && i === 1) {
        const low = v.toLowerCase();
        if (low === "done" || low === "completed" || low === "true") outArgs.push(true);
        else if (["todo", "undone", "incomplete", "remaining", "false"].includes(low)) outArgs.push(false);
        else outArgs.push(v.slice(0, 64));
      } else if (BIND_KEY_RE.test(v) && (NUMERIC_COMPUTED_OPS.has(op) || (op === "if" && i === 0) || knownKeys.has(v))) {
        outArgs.push({ $bind: v });
      } else {
        outArgs.push(v.slice(0, 64));
      }
    } else if (v && typeof v === "object" && !Array.isArray(v)) {
      const o = v as Record<string, unknown>;
      if (typeof o.$bind === "string" && BIND_KEY_RE.test(o.$bind)) outArgs.push({ $bind: o.$bind });
      else if (typeof o.var === "string" && BIND_KEY_RE.test(o.var)) outArgs.push({ $bind: o.var });
      else if (typeof o.bind === "string" && BIND_KEY_RE.test(o.bind)) outArgs.push({ $bind: o.bind });
      else {
        const inner = unwrapExpr(o);
        if (inner) {
          const norm = normalizeComputedExpr(inner, knownKeys, depth + 1);
          if (norm) outArgs.push({ $expr: norm });
        }
      }
    }
  }
  if (outArgs.length === 0 && op !== "coalesce") return null;
  return { op, args: outArgs };
}

function computedRefsKey(expr: Record<string, unknown>, target: string): boolean {
  const args = expr.args;
  if (!Array.isArray(args)) return false;
  for (const a of args) {
    if (!a || typeof a !== "object" || Array.isArray(a)) continue;
    const o = a as Record<string, unknown>;
    if (o.$bind === target) return true;
    if (o.$expr && typeof o.$expr === "object" && computedRefsKey(o.$expr as Record<string, unknown>, target)) return true;
  }
  return false;
}

function collectSnapshotKeys(snapshot: Record<string, unknown>): Set<string> {
  const keys = new Set<string>();
  for (const b of ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"]) {
    const bucket = snapshot[b];
    if (bucket && typeof bucket === "object" && !Array.isArray(bucket)) {
      for (const k of Object.keys(bucket as Record<string, unknown>)) keys.add(k);
    }
  }
  return keys;
}

function walkNode(
  node: unknown,
  allowedDomains: Set<string>
): void {
  if (!node || typeof node !== "object") return;
  const n = node as Record<string, unknown>;

  // Flatten accidental `props` wrapper without overwriting `type`.
  if (n.props && typeof n.props === "object" && !Array.isArray(n.props)) {
    for (const [pk, pv] of Object.entries(n.props as Record<string, unknown>)) {
      if (pk !== "type" && n[pk] === undefined) n[pk] = pv;
    }
    delete n.props;
  }

  if (["vStack", "hStack", "zStack", "grid"].includes(String(n.type || ""))) {
    if (!n.children && Array.isArray(n.items)) {
      n.children = n.items;
      delete n.items;
    }
    if (Array.isArray(n.children)) {
      n.children = n.children.filter((c) => c && typeof c === "object" && !Array.isArray(c));
    }
  }
  if (n.type === "text") {
    if (!n.style && typeof n.textStyle === "string") {
      n.style = n.textStyle;
      delete n.textStyle;
    }
    if (typeof n.style === "string" && ["title", "heading"].includes(n.style.toLowerCase())) {
      n.style = "headline";
    }
    if (!n.content && typeof n.text === "string") {
      n.content = n.text;
      delete n.text;
    } else if (!n.content && typeof n.value === "string") {
      n.content = n.value;
      delete n.value;
    }
  }
  if (n.type === "actionButton" && !n.label && typeof n.title === "string") {
    n.label = n.title;
    delete n.title;
  }
  if (n.type === "icon" && !n.sfSymbol) {
    if (typeof n.symbol === "string") { n.sfSymbol = n.symbol; delete n.symbol; }
    else if (typeof n.sfSymbolName === "string") { n.sfSymbol = n.sfSymbolName; delete n.sfSymbolName; }
  }
  if (n.type === "quickAddRow" && Array.isArray(n.amounts)) {
    const dedup: number[] = [];
    for (const rawAmt of n.amounts) {
      const num = Number(rawAmt);
      if (Number.isFinite(num) && num !== 0 && Math.abs(num) <= 10000 && !dedup.some((x) => Math.abs(x - num) < 1e-9)) {
        dedup.push(num);
      }
    }
    if (dedup.length === 1 && typeof n.counterKey === "string" && n.counterKey) {
      // Mutate in-place to primary actionButton so validator never rejects amounts.count < 2!
      const single = dedup[0];
      const unit = typeof n.unitLabel === "string" ? n.unitLabel : "";
      const prefix = single > 0 ? "+" : "";
      const action: Record<string, unknown> = {
        type: "incrementCounter",
        counterKey: n.counterKey,
        step: single,
        wrapToZero: false,
      };
      if (n.maxValue !== undefined) action.maxValue = Number(n.maxValue);
      const color = typeof n.color === "string" ? n.color : undefined;
      for (const k of Object.keys(n)) delete n[k];
      n.type = "actionButton";
      n.label = `${prefix}${single}${unit}`.slice(0, 28);
      n.style = "primary";
      if (color) n.color = color;
      n.action = action;
    } else if (dedup.length > 3) {
      n.amounts = dedup.slice(0, 3);
    } else if (dedup.length > 0) {
      n.amounts = dedup;
    }
  }

  if (n.action && typeof n.action === "object") {
    const a = n.action as Record<string, unknown>;
    if (a.type === "openURL") {
      if (Array.isArray(a.allowedDomains)) {
        for (const d of a.allowedDomains) {
          if (typeof d === "string" && d.trim()) {
            allowedDomains.add(d.trim().toLowerCase());
          }
        }
        delete a.allowedDomains;
      }
      if (Array.isArray(a.domainHost)) {
        a.domainHost = typeof a.domainHost[0] === "string" ? a.domainHost[0] : "";
      }
      const rawUrl = typeof a.urlTemplate === "string" ? a.urlTemplate : "";
      const norm = normalizeHttpsUrl(rawUrl);
      if (norm) {
        a.urlTemplate = norm.url;
        a.domainHost = norm.host;
        allowedDomains.add(norm.host);
      } else if (typeof a.domainHost === "string" && a.domainHost.trim()) {
        const host = a.domainHost.trim().toLowerCase();
        a.domainHost = host;
        a.urlTemplate = `https://${host}`;
        allowedDomains.add(host);
      }
    }
  }

  if (Array.isArray(n.children)) {
    for (const child of n.children) walkNode(child, allowedDomains);
  }
  if (n.child && typeof n.child === "object") {
    walkNode(n.child, allowedDomains);
  }
  if (n.show && typeof n.show === "object") {
    walkNode(n.show, allowedDomains);
  }
  if (n.otherwise && typeof n.otherwise === "object") {
    walkNode(n.otherwise, allowedDomains);
  }
  if (n.left && typeof n.left === "object") {
    walkNode(n.left, allowedDomains);
  }
  if (n.right && typeof n.right === "object") {
    walkNode(n.right, allowedDomains);
  }
}

function pruneInvalidEnum(obj: Record<string, unknown>, key: string, valid: Set<string>): void {
  if (typeof obj[key] === "string" && !valid.has(obj[key] as string)) {
    delete obj[key];
  }
}

export function normalizeWidgetResponse(raw: string, mode: string, prompt: string): string {
  const cleaned = mergeDuplicateBucketKeysInRaw(stripCodeFences(raw));
  let parsed: Record<string, unknown>;
  try {
    const obj = JSON.parse(cleaned);
    if (!obj || typeof obj !== "object" || Array.isArray(obj)) return cleaned;
    parsed = obj as Record<string, unknown>;
  } catch {
    return cleaned;
  }

  if (parsed.spec && typeof parsed.spec === "object" && !Array.isArray(parsed.spec)) {
    const spec = parsed.spec as Record<string, unknown>;

    // Default missing schemaVersion to 1 (fixes D1 rows #9–#15).
    if (spec.schemaVersion === undefined || spec.schemaVersion === null || spec.schemaVersion === "1") {
      spec.schemaVersion = 1;
    }

    // Hoist accidental nested spec.initialSnapshot (fixes D1 row #16).
    if (spec.initialSnapshot && typeof spec.initialSnapshot === "object" && !Array.isArray(spec.initialSnapshot)) {
      const nestedSnap = spec.initialSnapshot as Record<string, unknown>;
      const topSnap = (parsed.initialSnapshot && typeof parsed.initialSnapshot === "object" && !Array.isArray(parsed.initialSnapshot))
        ? (parsed.initialSnapshot as Record<string, unknown>)
        : {};
      if (Object.keys(topSnap).length === 0) {
        parsed.initialSnapshot = nestedSnap;
      } else {
        for (const [b, v] of Object.entries(nestedSnap)) {
          if (topSnap[b] === undefined) topSnap[b] = v;
        }
        parsed.initialSnapshot = topSnap;
      }
      delete spec.initialSnapshot;
    }

    // Title
    const rawTitle = typeof spec.title === "string" ? spec.title.trim() : "";
    spec.title = (rawTitle || "Custom Widget").slice(0, 32);

    // Refresh policy
    if (spec.refreshPolicy && typeof spec.refreshPolicy === "object") {
      const rp = spec.refreshPolicy as Record<string, unknown>;
      const rawCadence = typeof rp.cadence === "string" ? rp.cadence.trim() : "";
      if (rawCadence === "manual") rp.cadence = "manualTap";
      else if (rawCadence === "auto") rp.cadence = "autoIOS";
      else if (rawCadence === "unlocked") rp.cadence = "whenUnlocked";
      else if (!VALID_CADENCES.has(rawCadence)) rp.cadence = "manualTap";
      rp.mode = rp.mode === "aiSummary" ? "aiSummary" : "local";
    } else {
      spec.refreshPolicy = { mode: "local", cadence: "manualTap" };
    }

    // Enum hygiene
    pruneInvalidEnum(spec, "surfaceTheme", VALID_THEMES);
    pruneInvalidEnum(spec, "backgroundGradientTo", VALID_THEMES);
    pruneInvalidEnum(spec, "accentColor", VALID_COLORS);
    pruneInvalidEnum(spec, "fontDesign", VALID_FONTS);
    pruneInvalidEnum(spec, "borderStyle", VALID_BORDERS);
    pruneInvalidEnum(spec, "backgroundPattern", VALID_PATTERNS);
    pruneInvalidEnum(spec, "gradientDirection", VALID_GRADIENTS);
    pruneInvalidEnum(spec, "preferredFamily", VALID_FAMILIES);
    pruneInvalidEnum(spec, "typographyScale", VALID_SCALES);

    // Low-contrast accent auto-fix
    if (typeof spec.surfaceTheme === "string" && typeof spec.accentColor === "string") {
      const fix = LOW_CONTRAST_FIXES[spec.surfaceTheme]?.[spec.accentColor];
      if (fix) spec.accentColor = fix;
    }

    // allowedDomains set (must be initialized BEFORE walking slots, rootNode, or components)
    const allowedDomains = new Set<string>();
    if (Array.isArray(spec.allowedDomains)) {
      for (const d of spec.allowedDomains) {
        if (typeof d === "string" && d.trim()) {
          allowedDomains.add(d.trim().toLowerCase());
        }
      }
    }

    // Shell consistency + walk slots
    if (spec.slots && typeof spec.slots === "object" && !Array.isArray(spec.slots)) {
      const slotsObj = spec.slots as Record<string, unknown>;
      if (Object.keys(slotsObj).length > 0 && !spec.rootNode && (!spec.layout || spec.layout === "custom")) {
        const sec = slotsObj.secondary as Record<string, unknown> | undefined;
        spec.layout = sec && ["progressRing", "gauge", "activityRings"].includes(String(sec.type || ""))
          ? "splitRing"
          : "heroMetric";
      }
      for (const slotVal of Object.values(slotsObj)) {
        walkNode(slotVal, allowedDomains);
      }
    }

    // Normalize spec.computed
    const snapObj = (parsed.initialSnapshot && typeof parsed.initialSnapshot === "object" && !Array.isArray(parsed.initialSnapshot)
      ? parsed.initialSnapshot
      : {}) as Record<string, unknown>;
    if (spec.computed && typeof spec.computed === "object" && !Array.isArray(spec.computed)) {
      const knownKeys = collectSnapshotKeys(snapObj);
      const compMap = spec.computed as Record<string, unknown>;
      for (const k of Object.keys(compMap)) knownKeys.add(k);
      const cleanComp: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(compMap)) {
        if (v && typeof v === "object" && !Array.isArray(v)) {
          const norm = normalizeComputedExpr(v as Record<string, unknown>, knownKeys);
          if (norm && !computedRefsKey(norm, k)) cleanComp[k] = norm;
        }
      }
      if (Object.keys(cleanComp).length > 0) spec.computed = cleanComp;
      else delete spec.computed;
    }

    // openURL normalization on rootNode & components
    if (spec.rootNode) {
      walkNode(spec.rootNode, allowedDomains);
    }
    if (spec.components && typeof spec.components === "object" && !Array.isArray(spec.components)) {
      for (const component of Object.values(spec.components as Record<string, unknown>)) {
        walkNode(component, allowedDomains);
      }
    }
    if (allowedDomains.size > 0) {
      spec.allowedDomains = Array.from(allowedDomains);
    } else if (Array.isArray(spec.allowedDomains)) {
      spec.allowedDomains = [];
    }

    // Strip bogus eventKit bindings on non-calendar builds
    if (mode === "build" && !CALENDAR_PROMPT_RE.test(prompt)) {
      if (Array.isArray(spec.dataSourceBindings)) {
        const filtered = spec.dataSourceBindings.filter(
          (b) => !(b && typeof b === "object" && (b as Record<string, unknown>).sourceType === "eventKit")
        );
        spec.dataSourceBindings =
          filtered.length > 0 ? filtered : [{ sourceType: "local", readOnly: true }];
      }
    }

    // Strip dead undoCounter buttons when no counter controls exist.
    if (!specHasCounterControl(spec)) {
      if (spec.rootNode) spec.rootNode = stripDeadUndo(spec.rootNode) ?? spec.rootNode;
      if (spec.slots && typeof spec.slots === "object" && !Array.isArray(spec.slots)) {
        const cleanSlots: Record<string, unknown> = {};
        for (const [k, v] of Object.entries(spec.slots as Record<string, unknown>)) {
          const kept = stripDeadUndo(v);
          if (kept !== null && kept !== undefined) cleanSlots[k] = kept;
        }
        spec.slots = cleanSlots;
      }
    }

    if (!parsed.initialSnapshot || typeof parsed.initialSnapshot !== "object" || Array.isArray(parsed.initialSnapshot)) {
      parsed.initialSnapshot = {};
    }

    // Derive numberArrays[k] from checklists[k] when a heatmap/barChart/sparkline binds to a checklist key.
    const finalSnap = parsed.initialSnapshot as Record<string, unknown>;
    const clBucket = finalSnap.checklists && typeof finalSnap.checklists === "object" && !Array.isArray(finalSnap.checklists)
      ? (finalSnap.checklists as Record<string, unknown>)
      : null;
    if (clBucket) {
      const chartKeys = new Set<string>();
      const findChartKeys = (node: unknown) => {
        if (!node || typeof node !== "object" || Array.isArray(node)) return;
        const n = node as Record<string, unknown>;
        if (["heatmap", "barChart", "sparkline"].includes(String(n.type || "")) && typeof n.valuesBindKey === "string" && n.valuesBindKey) {
          chartKeys.add(n.valuesBindKey);
        }
        if (Array.isArray(n.children)) n.children.forEach(findChartKeys);
        for (const k of ["child", "show", "otherwise"]) findChartKeys(n[k]);
      };
      findChartKeys(spec.rootNode);
      if (spec.slots && typeof spec.slots === "object") Object.values(spec.slots as Record<string, unknown>).forEach(findChartKeys);
      const naBucket = (finalSnap.numberArrays && typeof finalSnap.numberArrays === "object" && !Array.isArray(finalSnap.numberArrays)
        ? finalSnap.numberArrays
        : {}) as Record<string, unknown>;
      let derived = false;
      for (const k of chartKeys) {
        if (Array.isArray(naBucket[k]) && (naBucket[k] as unknown[]).length >= 2) continue;
        const items = clBucket[k];
        if (Array.isArray(items) && items.length >= 2) {
          naBucket[k] = items.map((it) => (it && typeof it === "object" && (it as Record<string, unknown>).done === true ? 1 : 0));
          derived = true;
        }
      }
      if (derived) finalSnap.numberArrays = naBucket;
    }

    // Deterministically hydrate unresolved {packingDone}/{packingTotal}/{daysLeft} placeholders.
    {
      const tokens = new Set<string>();
      const phRe = /\{([A-Za-z][A-Za-z0-9_]{0,31})\}/g;
      const scanText = (t: unknown) => {
        if (typeof t !== "string") return;
        for (const m of t.matchAll(phRe)) tokens.add(m[1]);
      };
      const walkPH = (node: unknown) => {
        if (!node || typeof node !== "object" || Array.isArray(node)) return;
        const n = node as Record<string, unknown>;
        scanText(n.content);
        scanText(n.label);
        if (Array.isArray(n.children)) n.children.forEach(walkPH);
        for (const k of ["child", "show", "otherwise"]) walkPH(n[k]);
      };
      walkPH(spec.rootNode);
      if (spec.slots && typeof spec.slots === "object") Object.values(spec.slots as Record<string, unknown>).forEach(walkPH);

      const nums = (finalSnap.numbers && typeof finalSnap.numbers === "object" && !Array.isArray(finalSnap.numbers)
        ? finalSnap.numbers
        : {}) as Record<string, unknown>;
      const strs = (finalSnap.strings && typeof finalSnap.strings === "object" && !Array.isArray(finalSnap.strings)
        ? finalSnap.strings
        : {}) as Record<string, unknown>;
      const ts = (finalSnap.timestamps && typeof finalSnap.timestamps === "object" && !Array.isArray(finalSnap.timestamps)
        ? finalSnap.timestamps
        : {}) as Record<string, unknown>;
      const comp = (spec.computed && typeof spec.computed === "object" && !Array.isArray(spec.computed)
        ? { ...(spec.computed as Record<string, unknown>) }
        : {}) as Record<string, unknown>;
      const builtIns = new Set(["tasksRemaining", "completedCount", "totalCount"]);
      let compChanged = false;
      let numsChanged = false;
      const clKeys = clBucket ? Object.keys(clBucket).sort() : [];

      for (const tok of Array.from(tokens).sort()) {
        if (nums[tok] !== undefined || strs[tok] !== undefined || comp[tok] !== undefined || builtIns.has(tok)) continue;
        const low = tok.toLowerCase();
        if (clKeys.length > 0) {
          const clKey = clKeys.find((k) => low.startsWith(k.toLowerCase())) ?? clKeys[0];
          if (low.endsWith("done") || low.endsWith("completed")) {
            comp[tok] = { op: "countWhere", args: [{ $bind: clKey }, true] };
            compChanged = true;
            continue;
          }
          if (low.endsWith("total") || low.endsWith("count")) {
            comp[tok] = { op: "length", args: [{ $bind: clKey }] };
            compChanged = true;
            continue;
          }
        }
        if (low.includes("daysleft") || low.includes("daysuntil")) {
          const firstIso = Object.values(ts).find((v) => typeof v === "string" && !Number.isNaN(Date.parse(v))) as string | undefined;
          if (firstIso) {
            nums[tok] = Math.max(0, Math.ceil((Date.parse(firstIso) - Date.now()) / 86400000));
            numsChanged = true;
          }
        }
      }
      if (compChanged && Object.keys(comp).length <= 12) spec.computed = comp;
      if (numsChanged) finalSnap.numbers = nums;
    }

    // Promote cramped countdownHero Medium containing a checklist to Large so pills never clip.
    if (spec.preferredFamily === "medium" && spec.layout === "countdownHero") {
      let hasChecklist = false;
      const findCL = (node: unknown) => {
        if (hasChecklist || !node || typeof node !== "object" || Array.isArray(node)) return;
        const n = node as Record<string, unknown>;
        if (n.type === "checklist") { hasChecklist = true; return; }
        if (Array.isArray(n.children)) n.children.forEach(findCL);
        for (const k of ["child", "show", "otherwise"]) findCL(n[k]);
      };
      findCL(spec.rootNode);
      if (spec.slots && typeof spec.slots === "object") Object.values(spec.slots as Record<string, unknown>).forEach(findCL);
      if (hasChecklist) spec.preferredFamily = "large";
    }
  }

  return JSON.stringify(parsed);
}
