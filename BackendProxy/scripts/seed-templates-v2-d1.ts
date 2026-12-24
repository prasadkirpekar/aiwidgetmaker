// Idempotent D1 seed script for `templates_v2` (all 142 converted v2 templates).
// Leaves v1 `templates` table completely untouched!
// Run: CLOUDFLARE_API_TOKEN=... /opt/homebrew/bin/bun scripts/seed-templates-v2-d1.ts
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

const ACCOUNT_ID = "fe498648876eb9d3fbcdc13703401c08";
const DB_ID = "2103cddf-020e-4fb0-acd0-24a97bf74ab3";
const SEED_PATH = resolve(import.meta.dir, "templates_v2_seed.json");
const BATCH_SIZE = 15;

const TOKEN = process.env.CLOUDFLARE_API_TOKEN ?? process.env.CLOUDFLARE_TOKEN ?? "";
if (!TOKEN) {
  console.error("CLOUDFLARE_API_TOKEN is required");
  process.exit(1);
}

async function queryD1<T = Record<string, unknown>>(sql: string): Promise<T[]> {
  const resp = await fetch(
    `https://api.cloudflare.com/client/v4/accounts/${ACCOUNT_ID}/d1/database/${DB_ID}/query`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${TOKEN}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ sql }),
    }
  );
  const data = (await resp.json()) as {
    success?: boolean;
    errors?: unknown[];
    result?: Array<{ results?: T[] }>;
  };
  if (!resp.ok || !data.success) {
    throw new Error(`D1 query failed (${resp.status}): ${JSON.stringify(data.errors ?? data)}`);
  }
  return data.result?.[0]?.results ?? [];
}

function sqlStr(val: string): string {
  return `'${val.replace(/'/g, "''")}'`;
}

type V2SeedTemplate = {
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  family: string;
  spec: unknown;
  initialState: unknown;
};

async function main() {
  await queryD1(`CREATE TABLE IF NOT EXISTS templates_v2 (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    category TEXT NOT NULL,
    description TEXT,
    family TEXT NOT NULL DEFAULT 'medium',
    spec_json TEXT NOT NULL,
    state_json TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
  )`);
  await queryD1(`CREATE INDEX IF NOT EXISTS idx_templates_v2_active ON templates_v2(is_active, category, sort_order)`);
  console.log("OK: templates_v2 table & index ready.");

  const seed = JSON.parse(readFileSync(SEED_PATH, "utf8")) as { templates: V2SeedTemplate[] };
  for (let i = 0; i < seed.templates.length; i += BATCH_SIZE) {
    const chunk = seed.templates.slice(i, i + BATCH_SIZE);
    const valuesSql = chunk
      .map(
        (t) =>
          `(${sqlStr(t.id)}, ${sqlStr(t.title)}, ${sqlStr(t.category)}, ${sqlStr(t.description ?? "")}, ${sqlStr(t.family)}, ${sqlStr(JSON.stringify(t.spec))}, ${sqlStr(JSON.stringify(t.initialState))}, ${Number(t.sortOrder)}, 1, datetime('now'))`
      )
      .join(",\n");
    await queryD1(
      `INSERT OR REPLACE INTO templates_v2 (id, title, category, description, family, spec_json, state_json, sort_order, is_active, updated_at) VALUES\n${valuesSql}`
    );
    console.log(`Seeded ${Math.min(i + BATCH_SIZE, seed.templates.length)}/${seed.templates.length}`);
  }

  const [{ c: v2Count }] = await queryD1<{ c: number }>("SELECT COUNT(*) AS c FROM templates_v2 WHERE is_active = 1");
  const [{ c: v1Count }] = await queryD1<{ c: number }>("SELECT COUNT(*) AS c FROM templates WHERE is_active = 1");
  console.log(`Verified D1 counts: templates_v2=${v2Count} | templates(v1)=${v1Count}`);
  if (v2Count !== 142 || v1Count !== 142) {
    throw new Error(`Unexpected counts: v2=${v2Count}, v1=${v1Count}`);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
