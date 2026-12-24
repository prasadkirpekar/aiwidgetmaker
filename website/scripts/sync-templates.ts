// Syncs the canonical Widget Engine v2 JS renderer, registries, CSS, themes, and
// all 142 v2 templates into website/.
// Usage: /opt/homebrew/bin/bun website/scripts/sync-templates.ts

import fs from "fs";
import path from "path";
import { syncWidgetEngine } from "../../scripts/sync-widget-engine";

const repoRoot = path.resolve(import.meta.dir, "..", "..");
const webRoot = path.join(repoRoot, "website");

// 1. Sync shared/widget-engine -> BackendProxy/preview-src + website/src/lib + previewAssets.ts
syncWidgetEngine();

// 2. All 142 v2 templates JSON (for client-side search/filter/pagination) + slim TypeScript index
const seedRaw = JSON.parse(fs.readFileSync(path.join(repoRoot, "BackendProxy/scripts/templates_v2_seed.json"), "utf8"));
const rawTemplates = seedRaw.templates as Array<{
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  family?: "small" | "medium" | "large";
  spec: {
    format?: number;
    family?: "small" | "medium" | "large";
    style?: {
      theme?: string;
      accent?: string;
      font?: string;
    };
    [key: string]: unknown;
  };
}>;

const templates = rawTemplates.map((t) => ({
  id: t.id,
  title: t.title,
  category: t.category,
  description: t.description,
  sortOrder: t.sortOrder,
  family: (t.family || t.spec?.family || "medium") as "small" | "medium" | "large",
  spec: t.spec,
}));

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

const meta = templates.map((t) => ({
  id: t.id,
  title: t.title,
  category: t.category,
  description: t.description,
  showcaseFamily: t.family,
  surfaceTheme: String(t.spec?.style?.theme || "adaptive"),
  accentColor: String(t.spec?.style?.accent || "accent"),
  fontDesign: String(t.spec?.style?.font || "system"),
  sortOrder: t.sortOrder,
}));

fs.writeFileSync(
  path.join(webRoot, "src/data/templatesMeta.json"),
  JSON.stringify(meta)
);

console.log(`Synced v2 widgetEngine + themes + ${templates.length} v2 templates (initial batch: ${firstBatch.length}).`);
