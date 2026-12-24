// Idempotent D1 migration script for Engine v2 Milestone M2.
// Adds: accounts, identities, credit_purchases, generation_sessions,
//       ai_generation_logs columns (session_id, engine, attempt, format, error_codes, error_text),
//       and backfills existing `users` into `accounts` + `identities`.
// Run: CLOUDFLARE_API_TOKEN=... /opt/homebrew/bin/bun scripts/migrate-d1-m2.ts
const ACCOUNT_ID = "fe498648876eb9d3fbcdc13703401c08";
const DB_ID = "2103cddf-020e-4fb0-acd0-24a97bf74ab3";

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

const STATEMENTS = [
  `CREATE TABLE IF NOT EXISTS accounts (
    id TEXT PRIMARY KEY,
    credits INTEGER NOT NULL DEFAULT 9,
    starter_granted INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
  )`,
  `CREATE TABLE IF NOT EXISTS identities (
    provider TEXT NOT NULL,
    subject TEXT NOT NULL,
    account_id TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (provider, subject)
  )`,
  `CREATE INDEX IF NOT EXISTS idx_identities_account ON identities(account_id)`,
  `CREATE TABLE IF NOT EXISTS credit_purchases (
    store TEXT NOT NULL,
    transaction_id TEXT NOT NULL,
    account_id TEXT NOT NULL,
    product_id TEXT NOT NULL,
    credits_added INTEGER NOT NULL,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (store, transaction_id)
  )`,
  `CREATE INDEX IF NOT EXISTS idx_credit_purchases_account ON credit_purchases(account_id)`,
  `CREATE TABLE IF NOT EXISTS generation_sessions (
    id TEXT PRIMARY KEY,
    user_hash TEXT NOT NULL,
    mode TEXT NOT NULL,
    engine TEXT NOT NULL,
    provider TEXT NOT NULL,
    model TEXT NOT NULL,
    prompt TEXT NOT NULL,
    base_spec_json TEXT,
    capabilities_json TEXT,
    attempt INTEGER NOT NULL DEFAULT 1,
    schema_fallback INTEGER NOT NULL DEFAULT 0,
    last_output TEXT,
    last_errors_json TEXT,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    expires_at TEXT NOT NULL
  )`,
  `CREATE INDEX IF NOT EXISTS idx_gen_sessions_user_created ON generation_sessions(user_hash, created_at)`,
  `CREATE INDEX IF NOT EXISTS idx_gen_sessions_expires ON generation_sessions(expires_at)`,
];

const LOG_COLUMNS: Array<{ name: string; ddl: string }> = [
  { name: "session_id", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN session_id TEXT" },
  { name: "engine", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN engine TEXT DEFAULT 'hosted'" },
  { name: "attempt", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN attempt INTEGER DEFAULT 1" },
  { name: "format", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN format INTEGER DEFAULT 1" },
  { name: "error_codes", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN error_codes TEXT" },
  { name: "error_text", ddl: "ALTER TABLE ai_generation_logs ADD COLUMN error_text TEXT" },
];

async function main() {
  for (const sql of STATEMENTS) {
    await queryD1(sql);
    console.log("OK:", sql.split("\n")[0]);
  }

  // Check ai_generation_logs columns idempotently
  const cols = await queryD1<{ name: string }>("PRAGMA table_info(ai_generation_logs)");
  const existing = new Set(cols.map((c) => c.name));
  for (const col of LOG_COLUMNS) {
    if (existing.has(col.name)) {
      console.log("SKIP column (exists):", col.name);
      continue;
    }
    await queryD1(col.ddl);
    console.log("ADDED column:", col.name);
  }

  // Backfill legacy users into accounts + identities (deterministic id from apple_sub hash so reruns are idempotent)
  const users = await queryD1<{
    apple_sub: string;
    credits: number;
    starter_granted: number;
    created_at: string;
    updated_at: string;
  }>("SELECT apple_sub, credits, starter_granted, created_at, updated_at FROM users");

  let backfilled = 0;
  for (const u of users) {
    const already = await queryD1<{ account_id: string }>(
      `SELECT account_id FROM identities WHERE provider = 'apple' AND subject = '${u.apple_sub.replace(/'/g, "''")}'`
    );
    if (already.length > 0) continue;

    const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("acct:" + u.apple_sub));
    const acctId =
      "acct_" +
      Array.from(new Uint8Array(digest).slice(0, 12))
        .map((b) => b.toString(16).padStart(2, "0"))
        .join("");

    const esc = (s: string) => s.replace(/'/g, "''");
    await queryD1(
      `INSERT OR IGNORE INTO accounts (id, credits, starter_granted, created_at, updated_at) VALUES ('${acctId}', ${Number(u.credits)}, ${Number(u.starter_granted)}, '${esc(u.created_at)}', '${esc(u.updated_at)}')`
    );
    await queryD1(
      `INSERT OR IGNORE INTO identities (provider, subject, account_id, created_at) VALUES ('apple', '${esc(u.apple_sub)}', '${acctId}', '${esc(u.created_at)}')`
    );
    backfilled++;
  }

  const [{ c: userCount }] = await queryD1<{ c: number }>("SELECT COUNT(*) AS c FROM users");
  const [{ c: acctCount }] = await queryD1<{ c: number }>("SELECT COUNT(*) AS c FROM accounts");
  const [{ c: identCount }] = await queryD1<{ c: number }>("SELECT COUNT(*) AS c FROM identities");
  console.log(`Backfilled: ${backfilled} | users=${userCount} | accounts=${acctCount} | identities=${identCount}`);
  if (acctCount < userCount) {
    throw new Error(`Account count (${acctCount}) < legacy user count (${userCount})!`);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
