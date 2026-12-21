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

function walkNode(
  node: unknown,
  allowedDomains: Set<string>
): void {
  if (!node || typeof node !== "object") return;
  const n = node as Record<string, unknown>;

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
  const cleaned = stripCodeFences(raw);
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

    // allowedDomains + openURL normalization
    const allowedDomains = new Set<string>();
    if (Array.isArray(spec.allowedDomains)) {
      for (const d of spec.allowedDomains) {
        if (typeof d === "string" && d.trim()) {
          allowedDomains.add(d.trim().toLowerCase());
        }
      }
    }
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

    if (!parsed.initialSnapshot || typeof parsed.initialSnapshot !== "object" || Array.isArray(parsed.initialSnapshot)) {
      parsed.initialSnapshot = {};
    }
  }

  return JSON.stringify(parsed);
}
