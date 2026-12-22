// Syncs the single-source-of-truth widget engine, styles, themes, and all 142
// templates from BackendProxy/ into website/.
// Usage: /opt/homebrew/bin/bun website/scripts/sync-templates.ts

import fs from "fs";
import path from "path";
import { THEME_SWATCHES } from "../../BackendProxy/src/themes";

const repoRoot = path.resolve(import.meta.dir, "..", "..");
const webRoot = path.join(repoRoot, "website");

// 1. Shared JS renderer engine
const engineSrc = fs.readFileSync(path.join(repoRoot, "BackendProxy/preview-src/widget-engine.js"), "utf8");
fs.mkdirSync(path.join(webRoot, "src/lib"), { recursive: true });
fs.writeFileSync(
  path.join(webRoot, "src/lib/widgetEngine.js"),
  `// AUTO-GENERATED from BackendProxy/preview-src/widget-engine.js — do not edit directly.\n${engineSrc}`
);

// 2. Shared scoped widget CSS
const cssSrc = fs.readFileSync(path.join(repoRoot, "BackendProxy/preview-src/widget.css"), "utf8");
fs.writeFileSync(
  path.join(webRoot, "src/lib/widgetEngine.css"),
  `/* AUTO-GENERATED from BackendProxy/preview-src/widget.css — do not edit directly. */\n${cssSrc}`
);

// 3. Curated themes
fs.writeFileSync(
  path.join(webRoot, "src/lib/widgetThemes.ts"),
  `// AUTO-GENERATED from BackendProxy/src/themes.ts — do not edit directly.\nexport const WIDGET_THEMES = ${JSON.stringify(THEME_SWATCHES, null, 2)} as const;\n`
);

// 4. All 142 templates JSON (for client-side search/filter/pagination) + slim TypeScript index
const seedRaw = JSON.parse(fs.readFileSync(path.join(repoRoot, "BackendProxy/scripts/templates_seed.json"), "utf8"));
const templates = seedRaw.templates as Array<{
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  spec: {
    spec: Record<string, unknown>;
    initialSnapshot: Record<string, unknown>;
    showcaseFamily?: string;
    sourceLabel?: string;
    schemaVersion?: number;
  };
}>;

fs.mkdirSync(path.join(webRoot, "public/data"), { recursive: true });
fs.writeFileSync(
  path.join(webRoot, "public/data/templates.json"),
  JSON.stringify(templates)
);

const firstBatch = templates.slice(0, 18);
fs.writeFileSync(
  path.join(webRoot, "src/data/templatesFeatured.json"),
  JSON.stringify(firstBatch)
);

const meta = templates.map((t) => {
  const inner = t.spec.spec || {};
  return {
    id: t.id,
    title: t.title,
    category: t.category,
    description: t.description,
    showcaseFamily: (t.spec.showcaseFamily || inner.preferredFamily || "medium") as "small" | "medium" | "large",
    surfaceTheme: String(inner.surfaceTheme || "adaptive"),
    accentColor: String(inner.accentColor || "accent"),
    fontDesign: String(inner.fontDesign || "system"),
    sortOrder: t.sortOrder,
  };
});

fs.writeFileSync(
  path.join(webRoot, "src/data/templatesMeta.json"),
  JSON.stringify(meta)
);

console.log(`Synced widgetEngine + themes + ${templates.length} templates (initial batch: ${firstBatch.length}).`);
