// Converts all 142 v1 templates in templates_seed.json to Widget Engine v2,
// validates every single one through compile(), and verifies zero unresolved
// `{placeholders}` after evaluating derived expressions.
// Run: /opt/homebrew/bin/bun run convert-templates
import { readFileSync, writeFileSync } from "node:fs";
import { resolve } from "node:path";
import { compile } from "../src/engine/compile";
import { convertV1ToV2 } from "../src/engine/convertV1";
import { evaluateDerived, interpolate } from "../src/engine/runtime";
import type { Spec, WidgetNode } from "../src/engine/schema";

const seedPath = resolve(import.meta.dir, "templates_seed.json");
const outPath = resolve(import.meta.dir, "templates_v2_seed.json");

type V1TemplateEntry = {
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  spec: {
    spec: Record<string, unknown>;
    initialSnapshot?: Record<string, unknown>;
    showcaseFamily?: string;
  };
};

const raw = JSON.parse(readFileSync(seedPath, "utf8")) as { templates: V1TemplateEntry[] };

function checkUnresolvedPlaceholders(spec: Spec, stateValues: Record<string, unknown>): string[] {
  const derived = evaluateDerived(spec, stateValues as never, new Date("2026-12-24T00:00:00.000Z"));
  const stateTypes: Record<string, string> = {};
  for (const d of spec.state) stateTypes[d.key] = d.type;

  const issues: string[] = [];
  const checkText = (text: unknown, where: string) => {
    if (typeof text !== "string" || !text.includes("{")) return;
    const resolved = interpolate(text, stateValues as never, derived, stateTypes);
    if (/\{[a-zA-Z0-9_.-]+\}/.test(resolved)) {
      issues.push(`${where}: unresolved '${resolved}' (from '${text}')`);
    }
  };

  const walk = (node: WidgetNode, path: string) => {
    if (node.type === "text") checkText(node.content, `${path}.content`);
    else if (node.type === "badge") checkText(node.label, `${path}.label`);
    else if (node.type === "progressBar") checkText(node.label, `${path}.label`);
    else if (node.type === "gauge") checkText(node.label, `${path}.label`);
    else if (node.type === "stepper") checkText(node.label, `${path}.label`);
    else if (node.type === "qrCode") checkText(node.content, `${path}.content`);
    if (node.type === "when") {
      walk(node.show as WidgetNode, `${path}.show`);
      if (node.otherwise) walk(node.otherwise as WidgetNode, `${path}.otherwise`);
      return;
    }
    if (Array.isArray(node.children)) {
      (node.children as WidgetNode[]).forEach((c, i) => walk(c, `${path}.children[${i}]`));
    }
  };

  for (const [slotName, node] of Object.entries(spec.layout.slots)) {
    if (node) walk(node, `layout.slots.${slotName}`);
  }
  if (spec.accessory) {
    checkText(spec.accessory.title, "accessory.title");
    checkText(spec.accessory.subtitle, "accessory.subtitle");
  }
  return issues;
}

const convertedTemplates: Array<{
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  family: string;
  spec: Spec;
  initialState: unknown;
}> = [];

const failures: Array<{ id: string; errors: unknown }> = [];
const allWarnings: Array<{ id: string; warnings: string[] }> = [];

// Targeted live-binding fixes for 10 legacy v1 templates that had static text
// next to an interactive counter (caught by v2 compiler's dead_control check).
const LIVE_BINDING_FIXUPS: Record<string, Record<string, string>> = {
  "fin-budget-split": { "$3,240 of $4,500 spent": "${spent} of $4,500 spent" },
  "hab-hydration-bar": { "1,250 of 2,500 ml": "{ml} of 2,500 ml" },
  "hab-28day-grid": { "STREAK GRID": "STREAK · {today}/5" },
  "pro-focus-week": { "26.5 focused hours this week": "{today}h today · 26.5h week" },
  "fun-dinner-pick": { "TONIGHT'S DINNER": "DINNER · {nights}x" },
  "fun-vibe-switch": { "LIVE VIBE": "VIBE · {hrs}h" },
  "fin-weekly-save": { "$1,120 saved in 7 weeks": "${today} today · $1,120 week" },
  "hab-weekly-run": { "24.5 miles this week": "{today} mi today · 24.5 mi week" },
  "fun-run-club": { "31 miles together": "{today} mi today · 31 mi club" },
  "pro-commit-grid": { COMMITS: "COMMITS · {today}" },
};

function applyLiveBindingFixup(id: string, spec: Spec): void {
  const map = LIVE_BINDING_FIXUPS[id];
  if (!map) return;
  const walk = (n: WidgetNode) => {
    if (n.type === "text" && typeof n.content === "string" && map[n.content]) {
      n.content = map[n.content];
    }
    if (Array.isArray(n.children)) {
      for (const c of n.children as WidgetNode[]) walk(c);
    }
    if (n.type === "when") {
      walk(n.show as WidgetNode);
      if (n.otherwise) walk(n.otherwise as WidgetNode);
    }
  };
  for (const node of Object.values(spec.layout.slots)) {
    if (node) walk(node);
  }
}

for (const entry of raw.templates) {
  const { spec: v2Spec, warnings: convWarnings } = convertV1ToV2({
    spec: entry.spec.spec,
    initialSnapshot: entry.spec.initialSnapshot,
    showcaseFamily: entry.spec.showcaseFamily,
  });

  // Preserve outer template slug id if present
  v2Spec.id = entry.id;
  applyLiveBindingFixup(entry.id, v2Spec);

  const compiled = compile(v2Spec, {
    mode: "build",
    prompt: `${entry.title} ${entry.description}`,
  });

  if (!compiled.ok) {
    failures.push({ id: entry.id, errors: compiled.errors });
    continue;
  }

  const unresolved = checkUnresolvedPlaceholders(compiled.spec, compiled.state.values);
  if (unresolved.length > 0) {
    failures.push({ id: entry.id, errors: unresolved });
    continue;
  }

  const combinedWarnings = [
    ...convWarnings,
    ...compiled.warnings.map((w) => `[${w.code}] ${w.message}`),
  ];
  if (combinedWarnings.length > 0) {
    allWarnings.push({ id: entry.id, warnings: combinedWarnings });
  }

  convertedTemplates.push({
    id: entry.id,
    title: entry.title,
    category: entry.category,
    description: entry.description,
    sortOrder: entry.sortOrder,
    family: compiled.spec.family,
    spec: compiled.spec,
    initialState: compiled.state,
  });
}

if (failures.length > 0) {
  console.error(`FAILED: ${failures.length} of ${raw.templates.length} templates failed v2 conversion:`);
  for (const f of failures.slice(0, 25)) {
    console.error(`  - ${f.id}:`, JSON.stringify(f.errors));
  }
  process.exit(1);
}

writeFileSync(
  outPath,
  JSON.stringify(
    {
      format: 2,
      count: convertedTemplates.length,
      templates: convertedTemplates,
    },
    null,
    2
  ) + "\n",
  "utf8"
);

console.log(`SUCCESS: Converted & compiled ${convertedTemplates.length}/${raw.templates.length} templates with 0 errors and 0 unresolved placeholders.`);
console.log(`Warnings (${allWarnings.length} templates):`, allWarnings.slice(0, 10));
