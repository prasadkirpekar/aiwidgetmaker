import { sha256Hex, verifySessionToken } from "./auth";
import { STARTER_CREDITS, type Env } from "./types";

export type IdentityProvider = "apple" | "google";
export type PurchaseStore = "app_store" | "play";

export type ResolvedAccount = {
  accountId: string;
  tokenSub: string;
  appleSub: string | null;
  userHash: string;
  balance: number;
};

function randomAccountId(): string {
  const bytes = new Uint8Array(12);
  crypto.getRandomValues(bytes);
  return "acct_" + Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

/**
 * Finds or creates a platform-neutral account for an external identity (Apple/Google).
 * Seamlessly bridges existing legacy `users` rows (preserving exact credits balance).
 */
export async function upsertIdentityAccount(
  env: Env,
  provider: IdentityProvider,
  subject: string
): Promise<{
  accountId: string;
  subject: string;
  balance: number;
  creditsGranted: number;
}> {
  const existing = await env.DB.prepare(
    "SELECT i.account_id AS account_id, a.credits AS credits FROM identities i JOIN accounts a ON a.id = i.account_id WHERE i.provider = ? AND i.subject = ?"
  )
    .bind(provider, subject)
    .first<{ account_id: string; credits: number }>();

  if (existing) {
    return {
      accountId: existing.account_id,
      subject,
      balance: existing.credits,
      creditsGranted: 0,
    };
  }

  // Bridge existing legacy `users` row for Apple identities
  if (provider === "apple") {
    const legacy = await env.DB.prepare(
      "SELECT credits, starter_granted FROM users WHERE apple_sub = ?"
    )
      .bind(subject)
      .first<{ credits: number; starter_granted: number }>();

    if (legacy) {
      const accountId = randomAccountId();
      await env.DB.prepare(
        "INSERT OR IGNORE INTO accounts (id, credits, starter_granted) VALUES (?, ?, ?)"
      )
        .bind(accountId, legacy.credits, legacy.starter_granted)
        .run();
      await env.DB.prepare(
        "INSERT OR IGNORE INTO identities (provider, subject, account_id) VALUES (?, ?, ?)"
      )
        .bind(provider, subject, accountId)
        .run();
      const linked = await env.DB.prepare(
        "SELECT i.account_id AS account_id, a.credits AS credits FROM identities i JOIN accounts a ON a.id = i.account_id WHERE i.provider = ? AND i.subject = ?"
      )
        .bind(provider, subject)
        .first<{ account_id: string; credits: number }>();
      return {
        accountId: linked?.account_id ?? accountId,
        subject,
        balance: linked?.credits ?? legacy.credits,
        creditsGranted: 0,
      };
    }
  }

  // Brand-new account
  const accountId = randomAccountId();
  await env.DB.prepare(
    "INSERT OR IGNORE INTO accounts (id, credits, starter_granted) VALUES (?, ?, 1)"
  )
    .bind(accountId, STARTER_CREDITS)
    .run();
  await env.DB.prepare(
    "INSERT OR IGNORE INTO identities (provider, subject, account_id) VALUES (?, ?, ?)"
  )
    .bind(provider, subject, accountId)
    .run();

  if (provider === "apple") {
    await env.DB.prepare(
      "INSERT OR IGNORE INTO users (apple_sub, credits, starter_granted) VALUES (?, ?, 1)"
    )
      .bind(subject, STARTER_CREDITS)
      .run();
  }

  const finalRow = await env.DB.prepare(
    "SELECT i.account_id AS account_id, a.credits AS credits FROM identities i JOIN accounts a ON a.id = i.account_id WHERE i.provider = ? AND i.subject = ?"
  )
    .bind(provider, subject)
    .first<{ account_id: string; credits: number }>();

  return {
    accountId: finalRow?.account_id ?? accountId,
    subject,
    balance: finalRow?.credits ?? STARTER_CREDITS,
    creditsGranted: STARTER_CREDITS,
  };
}

/**
 * Verifies a Bearer session JWT and resolves it to a platform-neutral account.
 * Supports both legacy tokens (`sub = appleSub`) and v2 tokens (`sub = accountId`).
 */
export async function resolveAccountFromSession(
  env: Env,
  req: Request
): Promise<ResolvedAccount> {
  const tokenSub = await verifySessionToken(req, env.SESSION_SECRET);

  // 1. Check direct accounts.id match (v2 session token)
  const acct = await env.DB.prepare(
    "SELECT id, credits FROM accounts WHERE id = ?"
  )
    .bind(tokenSub)
    .first<{ id: string; credits: number }>();

  if (acct) {
    const appleId = await env.DB.prepare(
      "SELECT subject FROM identities WHERE account_id = ? AND provider = 'apple'"
    )
      .bind(acct.id)
      .first<{ subject: string }>();
    const appleSub = appleId?.subject ?? null;
    const userHash = (await sha256Hex(appleSub ?? acct.id)).slice(0, 16);
    return {
      accountId: acct.id,
      tokenSub,
      appleSub,
      userHash,
      balance: acct.credits,
    };
  }

  // 2. Check identity match (legacy v1 token where sub == apple_sub)
  const ident = await env.DB.prepare(
    "SELECT i.account_id AS account_id, a.credits AS credits FROM identities i JOIN accounts a ON a.id = i.account_id WHERE i.provider = 'apple' AND i.subject = ?"
  )
    .bind(tokenSub)
    .first<{ account_id: string; credits: number }>();

  if (ident) {
    const userHash = (await sha256Hex(tokenSub)).slice(0, 16);
    return {
      accountId: ident.account_id,
      tokenSub,
      appleSub: tokenSub,
      userHash,
      balance: ident.credits,
    };
  }

  // 3. Lazy-migrate legacy `users` row if it predates the backfill
  const legacy = await env.DB.prepare(
    "SELECT credits, starter_granted FROM users WHERE apple_sub = ?"
  )
    .bind(tokenSub)
    .first<{ credits: number; starter_granted: number }>();

  if (!legacy) {
    throw new Error("account_not_found");
  }

  const migrated = await upsertIdentityAccount(env, "apple", tokenSub);
  const userHash = (await sha256Hex(tokenSub)).slice(0, 16);
  return {
    accountId: migrated.accountId,
    tokenSub,
    appleSub: tokenSub,
    userHash,
    balance: migrated.balance,
  };
}

/**
 * Atomically deducts credits from `accounts` and mirrors the updated balance into
 * legacy `users` (when linked to an Apple identity) so v1 and v2 share one balance.
 */
export async function deductAccountCredits(
  env: Env,
  accountId: string,
  appleSub: string | null,
  cost: number
): Promise<{ ok: boolean; remaining: number }> {
  if (cost <= 0) {
    const cur = await env.DB.prepare("SELECT credits FROM accounts WHERE id = ?")
      .bind(accountId)
      .first<{ credits: number }>();
    return { ok: true, remaining: cur?.credits ?? 0 };
  }

  const upd = await env.DB.prepare(
    "UPDATE accounts SET credits = credits - ?, updated_at = datetime('now') WHERE id = ? AND credits >= ?"
  )
    .bind(cost, accountId, cost)
    .run();

  if (!upd.meta || !upd.meta.changes) {
    return { ok: false, remaining: 0 };
  }

  const after = await env.DB.prepare("SELECT credits FROM accounts WHERE id = ?")
    .bind(accountId)
    .first<{ credits: number }>();
  const remaining = after?.credits ?? 0;

  if (appleSub) {
    await env.DB.prepare(
      "UPDATE users SET credits = ?, updated_at = datetime('now') WHERE apple_sub = ?"
    )
      .bind(remaining, appleSub)
      .run()
      .catch(() => {});
  }

  return { ok: true, remaining };
}

export async function addAccountPurchase(
  env: Env,
  accountId: string,
  appleSub: string | null,
  store: PurchaseStore,
  productId: string,
  txId: string,
  creditsAdded: number
): Promise<{ added: number; balance: number }> {
  const ins = await env.DB.prepare(
    "INSERT OR IGNORE INTO credit_purchases (store, transaction_id, account_id, product_id, credits_added) VALUES (?, ?, ?, ?, ?)"
  )
    .bind(store, txId, accountId, productId, creditsAdded)
    .run();

  const isNew = Boolean(ins.meta?.changes && ins.meta.changes > 0);
  if (isNew) {
    if (store === "app_store" && appleSub) {
      await env.DB.prepare(
        "INSERT OR IGNORE INTO iap_transactions (transaction_id, device_install_id, product_id, credits_added) VALUES (?, ?, ?, ?)"
      )
        .bind(txId, appleSub, productId, creditsAdded)
        .run()
        .catch(() => {});
    }
    await env.DB.prepare(
      "UPDATE accounts SET credits = credits + ?, updated_at = datetime('now') WHERE id = ?"
    )
      .bind(creditsAdded, accountId)
      .run();
  }

  const row = await env.DB.prepare("SELECT credits FROM accounts WHERE id = ?")
    .bind(accountId)
    .first<{ credits: number }>();
  const balance = row?.credits ?? 0;

  if (isNew && appleSub) {
    await env.DB.prepare(
      "INSERT INTO users (apple_sub, credits, starter_granted) VALUES (?, ?, 1) ON CONFLICT(apple_sub) DO UPDATE SET credits = ?, updated_at = datetime('now')"
    )
      .bind(appleSub, balance, balance)
      .run()
      .catch(() => {});
  }

  return { added: isNew ? creditsAdded : 0, balance };
}

export async function deleteAccountCompletely(
  env: Env,
  accountId: string,
  appleSub: string | null,
  userHash: string
): Promise<void> {
  await env.DB.prepare("DELETE FROM generation_sessions WHERE user_hash = ?")
    .bind(userHash)
    .run()
    .catch(() => {});
  await env.DB.prepare("DELETE FROM ai_generation_logs WHERE user_hash = ?")
    .bind(userHash)
    .run()
    .catch(() => {});
  await env.DB.prepare("DELETE FROM credit_purchases WHERE account_id = ?")
    .bind(accountId)
    .run()
    .catch(() => {});
  if (appleSub) {
    await env.DB.prepare("DELETE FROM iap_transactions WHERE device_install_id = ?")
      .bind(appleSub)
      .run()
      .catch(() => {});
    await env.DB.prepare("DELETE FROM users WHERE apple_sub = ?")
      .bind(appleSub)
      .run()
      .catch(() => {});
  }
  await env.DB.prepare("DELETE FROM identities WHERE account_id = ?")
    .bind(accountId)
    .run()
    .catch(() => {});
  await env.DB.prepare("DELETE FROM accounts WHERE id = ?")
    .bind(accountId)
    .run()
    .catch(() => {});
}
