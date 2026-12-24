import {
  addAccountPurchase,
  deductAccountCredits,
  resolveAccountFromSession,
  upsertIdentityAccount,
} from "../accounts";
import { sha256Hex, signSessionToken, verifyAppleIdentityToken } from "../auth";
import { COST, MAX_GLOBAL_CALLS_PER_DAY, MAX_USER_CALLS_PER_HOUR, type Env, type ExecutionContext } from "../types";
import { compile } from "./compile";
import { buildPublicAIConfig } from "./config";
import { convertV1ToV2 } from "./convertV1";
import {
  continueByokSession,
  newSessionId,
  orchestrateHosted,
  startByokSession,
  type AttemptLogEntry,
  type GenerationSessionRecord,
  type SessionStore,
} from "./generate";
import { buildRepairPrompts } from "./prompts";
import { runHostedV2Model, type ProviderID } from "./providers";
import {
  AdapterInputError,
  AdapterUpstreamError,
  executeServerAdapter,
} from "../sources/adapters";
import {
  InferSourceRequestSchema,
  MAX_INFER_PER_HOUR,
  MAX_INFER_SAMPLE_BYTES,
  inferSourceSchema,
} from "../sources/infer";
import { CapabilitiesSchema, SpecSchema, type Capabilities, type Spec } from "./schema";

const MAX_BYOK_SESSIONS_PER_HOUR = 60;
const MAX_COMPILE_PER_HOUR = 120;
const VALID_PROVIDERS = new Set<ProviderID>(["openai", "anthropic", "gemini", "custom"]);

function jsonResp(obj: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "content-type": "application/json", ...extraHeaders },
  });
}

function normalizePromptKey(prompt: string): string {
  return prompt.trim().toLowerCase().replace(/\s+/g, " ");
}

function createD1SessionStore(env: Env): SessionStore {
  return {
    async create(s: GenerationSessionRecord) {
      await env.DB.prepare(
        `INSERT INTO generation_sessions
          (id, user_hash, mode, engine, provider, model, prompt, base_spec_json, capabilities_json, attempt, schema_fallback, last_output, last_errors_json, expires_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
      )
        .bind(
          s.id,
          s.user_hash,
          s.mode,
          s.engine,
          s.provider,
          s.model,
          s.prompt,
          s.base_spec_json,
          s.capabilities_json,
          s.attempt,
          s.schema_fallback,
          s.last_output,
          s.last_errors_json,
          s.expires_at
        )
        .run();
    },
    async get(id: string, userHash: string) {
      return env.DB.prepare(
        `SELECT id, user_hash, mode, engine, provider, model, prompt, base_spec_json, capabilities_json, attempt, schema_fallback, last_output, last_errors_json, created_at, expires_at
         FROM generation_sessions WHERE id = ? AND user_hash = ?`
      )
        .bind(id, userHash)
        .first<GenerationSessionRecord>();
    },
    async update(s: GenerationSessionRecord) {
      await env.DB.prepare(
        `UPDATE generation_sessions
         SET attempt = ?, schema_fallback = ?, last_output = ?, last_errors_json = ?
         WHERE id = ? AND user_hash = ?`
      )
        .bind(s.attempt, s.schema_fallback, s.last_output, s.last_errors_json, s.id, s.user_hash)
        .run();
    },
    async delete(id: string) {
      await env.DB.prepare("DELETE FROM generation_sessions WHERE id = ?").bind(id).run();
    },
    async pruneExpired() {
      await env.DB.prepare("DELETE FROM generation_sessions WHERE expires_at < datetime('now')").run();
    },
  };
}

function logV2AttemptAsync(
  env: Env,
  ctx: ExecutionContext | undefined,
  accountId: string,
  entry: AttemptLogEntry
): void {
  // Structured Worker observability log (never emits BYOK prompt or output!)
  console.log(
    JSON.stringify({
      event: entry.ok ? "v2_done" : entry.isRepair ? "v2_repair_fail" : "v2_compile_fail",
      sessionId: entry.sessionId,
      engine: entry.engine,
      mode: entry.mode,
      model: entry.model,
      attempt: entry.attempt,
      cacheHit: entry.cacheHit,
      latencyMs: entry.latencyMs,
      errorCodes: entry.errorCodes,
    })
  );

  const safePrompt = entry.engine === "byok" ? "[byok-redacted]" : entry.prompt.slice(0, 500);
  const safeResp = entry.engine === "byok" ? "{}" : entry.responseJson.slice(0, 16000);
  const errorCodesCsv = entry.errorCodes.length > 0 ? entry.errorCodes.join(",") : null;

  const promise = env.DB.prepare(
    `INSERT INTO ai_generation_logs
      (user_hash, mode, model, cache_hit, is_repair, prompt, enhanced_prompt, response_json, latency_ms, schema_version, session_id, engine, attempt, format, error_codes, error_text)
     SELECT ?, ?, ?, ?, ?, ?, NULL, ?, ?, 'v2', ?, ?, ?, 2, ?, ?
     WHERE EXISTS (SELECT 1 FROM accounts WHERE id = ?)`
  )
    .bind(
      entry.userHash,
      entry.mode,
      entry.model,
      entry.cacheHit ? 1 : 0,
      entry.isRepair ? 1 : 0,
      safePrompt,
      safeResp,
      Math.max(0, Math.round(entry.latencyMs)),
      entry.sessionId,
      entry.engine,
      entry.attempt,
      errorCodesCsv,
      entry.errorText ? entry.errorText.slice(0, 600) : null,
      accountId
    )
    .run()
    .catch(() => {});

  if (ctx?.waitUntil) ctx.waitUntil(promise);
}

export function handleGetAIConfig(url: URL, env: Env): Response {
  const rawPlatform = (url.searchParams.get("platform") || "").trim().toLowerCase();
  const platform =
    rawPlatform === "ios" || rawPlatform === "android" ? rawPlatform : undefined;
  return jsonResp(buildPublicAIConfig(env, platform), 200, {
    "cache-control": "public, max-age=300, s-maxage=1800",
  });
}

export async function handleAuthSession(req: Request, env: Env): Promise<Response> {
  if (!env.SESSION_SECRET) return jsonResp({ error: "auth_not_configured" }, 500);
  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const provider = String(body.provider || "").trim().toLowerCase();

  if (provider !== "apple") {
    return jsonResp(
      { error: "unsupported_provider", detail: "Supported providers: apple (google coming with Android)." },
      400
    );
  }

  const identityToken = String(body.identityToken || "").trim();
  const rawNonce = body.rawNonce ? String(body.rawNonce).trim() : "";
  if (!identityToken) return jsonResp({ error: "identityToken required" }, 400);

  let applePayload: { sub: string };
  try {
    applePayload = await verifyAppleIdentityToken(identityToken, rawNonce);
  } catch (err) {
    return jsonResp({ error: "apple_auth_failed", detail: String((err as Error).message || err) }, 401);
  }

  const acct = await upsertIdentityAccount(env, "apple", applePayload.sub);
  const sessionToken = await signSessionToken(acct.accountId, env.SESSION_SECRET);
  return jsonResp({
    sessionToken,
    accountId: acct.accountId,
    userId: acct.subject,
    balance: acct.balance,
    creditsGranted: acct.creditsGranted,
  });
}

export async function handleCompileRoute(
  req: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  let account;
  try {
    account = await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const compileRate = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM ai_generation_logs WHERE user_hash = ? AND mode = 'compile' AND created_at >= datetime('now', '-1 hour')"
  )
    .bind(account.userHash)
    .first<{ c: number }>();
  if (Number(compileRate?.c ?? 0) >= MAX_COMPILE_PER_HOUR) {
    return jsonResp({ error: "rate_limit_exceeded", detail: "Hourly compile limit reached." }, 429);
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const raw = body.rawModelOutput ?? body.spec ?? body.raw;
  if (raw === undefined || raw === null) {
    return jsonResp({ error: "rawModelOutput required" }, 400);
  }
  const mode = body.mode === "edit" ? "edit" : "build";
  const prompt = typeof body.prompt === "string" ? body.prompt.trim().slice(0, 800) : "";

  let baseSpec: Spec | undefined;
  if (body.baseSpec) {
    const parsedBase = SpecSchema.safeParse(body.baseSpec);
    if (!parsedBase.success) {
      return jsonResp({ error: "invalid_base_spec", detail: parsedBase.error.issues[0]?.message }, 400);
    }
    baseSpec = parsedBase.data;
  }

  let capabilities: Capabilities | undefined;
  if (body.capabilities) {
    const parsedCap = CapabilitiesSchema.safeParse(body.capabilities);
    if (!parsedCap.success) {
      return jsonResp({ error: "invalid_capabilities", detail: parsedCap.error.issues[0]?.message }, 400);
    }
    capabilities = parsedCap.data;
  }

  const result = compile(raw as string | object, {
    mode,
    prompt,
    baseSpec,
    capabilities,
  });

  if (result.ok) {
    return jsonResp({
      ok: true,
      spec: result.spec,
      state: result.state,
      notice: result.notice,
      designBrief: result.designBrief,
      warnings: result.warnings,
    });
  }

  // Record compile failure count without storing user BYOK payloads
  const logPromise = env.DB.prepare(
    `INSERT INTO ai_generation_logs
      (user_hash, mode, model, cache_hit, is_repair, prompt, response_json, latency_ms, schema_version, session_id, engine, attempt, format, error_codes, error_text)
     SELECT ?, 'compile', 'compiler', 0, 0, '[compile-redacted]', '{}', 0, 'v2', ?, 'compile', 1, 2, ?, ?
     WHERE EXISTS (SELECT 1 FROM accounts WHERE id = ?)`
  )
    .bind(
      account.userHash,
      newSessionId(),
      [...new Set(result.errors.map((e) => e.code))].join(","),
      result.errors.slice(0, 6).map((e) => `${e.code}@${e.path}`).join(",").slice(0, 400),
      account.accountId
    )
    .run()
    .catch(() => {});
  if (ctx?.waitUntil) ctx.waitUntil(logPromise);

  const failingOutput = typeof raw === "string" ? raw : JSON.stringify(raw);
  const repairPrompt = buildRepairPrompts({
    mode,
    prompt,
    baseSpec,
    capabilities,
    failingOutput,
    errors: result.errors,
  }).userPrompt;

  return jsonResp({ ok: false, errors: result.errors, repairPrompt }, 200);
}

export async function handleGenerateRoute(
  req: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  let account;
  try {
    account = await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const mode = body.mode === "edit" ? "edit" : body.mode === "build" ? "build" : null;
  if (!mode) return jsonResp({ error: "invalid_mode", detail: "mode must be 'build' or 'edit'" }, 400);

  const prompt = typeof body.prompt === "string" ? body.prompt.trim().slice(0, 800) : "";
  if (!prompt) return jsonResp({ error: "prompt required" }, 400);

  let baseSpec: Spec | undefined;
  if (body.baseSpec) {
    const parsedBase = SpecSchema.safeParse(body.baseSpec);
    if (!parsedBase.success) {
      return jsonResp({ error: "invalid_base_spec", detail: parsedBase.error.issues[0]?.message }, 400);
    }
    baseSpec = parsedBase.data;
  }
  if (mode === "edit" && !baseSpec) {
    return jsonResp({ error: "baseSpec required for edit mode" }, 400);
  }

  let capabilities: Capabilities | undefined;
  if (body.capabilities) {
    const parsedCap = CapabilitiesSchema.safeParse(body.capabilities);
    if (!parsedCap.success) {
      return jsonResp({ error: "invalid_capabilities", detail: parsedCap.error.issues[0]?.message }, 400);
    }
    capabilities = parsedCap.data;
  }

  const engine = (body.engine ?? { kind: "hosted" }) as Record<string, unknown>;
  const engineKind = engine.kind === "byok" ? "byok" : "hosted";
  const { resolveRemoteConfig } = await import("../types");
  const { features } = resolveRemoteConfig(env);

  if (engineKind === "byok" && !features.byokEnabled) {
    return jsonResp(
      { error: "byok_disabled", detail: "Own API Key mode is temporarily unavailable." },
      503
    );
  }
  if (engineKind === "hosted" && !features.hostedAIEnabled) {
    return jsonResp(
      {
        error: "hosted_ai_disabled",
        detail: "Hosted Widget AI is temporarily paused. Connect your own API key (BYOK) or use ChatGPT, Claude, or Gemini MCP instead.",
      },
      503
    );
  }

  if (engineKind === "byok") {
    const provider = String(engine.provider || "").trim().toLowerCase() as ProviderID;
    const model = String(engine.model || "").trim().slice(0, 120);
    if (!VALID_PROVIDERS.has(provider) || !model) {
      return jsonResp({ error: "invalid_byok_engine", detail: "Valid provider and model required." }, 400);
    }

    const rate = await env.DB.prepare(
      "SELECT COUNT(*) AS c FROM ai_generation_logs WHERE user_hash = ? AND engine = 'byok' AND attempt = 1 AND created_at >= datetime('now', '-1 hour')"
    )
      .bind(account.userHash)
      .first<{ c: number }>();
    if (Number(rate?.c ?? 0) >= MAX_BYOK_SESSIONS_PER_HOUR) {
      return jsonResp({ error: "rate_limit_exceeded", detail: "Hourly BYOK generation limit reached." }, 429);
    }

    const relay = await startByokSession(
      {
        userHash: account.userHash,
        mode,
        provider,
        model,
        prompt,
        baseSpec,
        capabilities,
      },
      createD1SessionStore(env)
    );
    return jsonResp(relay);
  }

  // Hosted mode
  if (!env.AI) return jsonResp({ error: "workers_ai_not_bound" }, 501);
  const cost = mode === "build" ? COST.build : COST.edit;
  if (account.balance < cost) {
    return jsonResp({ error: "insufficient_credits", balance: account.balance }, 402);
  }

  // Check D1 v2 prompt cache for fresh builds with no live granted/custom sources
  const hasLiveCaps = Boolean(
    capabilities &&
      ((capabilities.custom && capabilities.custom.length > 0) ||
        Object.values(capabilities.sources).some((s) => s === "granted" || s === "notDetermined"))
  );
  const cacheEligible = mode === "build" && !baseSpec && !hasLiveCaps;
  const promptHash = cacheEligible
    ? await sha256Hex(`v2:${normalizePromptKey(prompt)}`)
    : "";

  if (cacheEligible && promptHash) {
    const cached = await env.DB.prepare(
      "SELECT response_json, model FROM ai_prompt_cache WHERE prompt_hash = ? AND schema_version = 'v2'"
    )
      .bind(promptHash)
      .first<{ response_json: string; model: string }>();

    if (cached?.response_json) {
      const recompiled = compile(cached.response_json, { mode: "build", prompt, capabilities });
      if (recompiled.ok) {
        const ded = await deductAccountCredits(env, account.accountId, account.appleSub, cost);
        if (!ded.ok) return jsonResp({ error: "insufficient_credits" }, 402);
        const sessionId = newSessionId();
        logV2AttemptAsync(env, ctx, account.accountId, {
          sessionId,
          userHash: account.userHash,
          mode: "build",
          engine: "hosted",
          model: cached.model,
          attempt: 1,
          isRepair: false,
          cacheHit: true,
          prompt,
          responseJson: cached.response_json,
          latencyMs: 0,
          ok: true,
          errorCodes: [],
          errorText: null,
        });
        const hitUpdate = env.DB.prepare(
          "UPDATE ai_prompt_cache SET hit_count = hit_count + 1, last_hit_at = datetime('now') WHERE prompt_hash = ?"
        )
          .bind(promptHash)
          .run()
          .catch(() => {});
        if (ctx?.waitUntil) ctx.waitUntil(hitUpdate);
        return jsonResp({
          status: "done",
          sessionId,
          spec: recompiled.spec,
          state: recompiled.state,
          notice: recompiled.notice,
          warnings: recompiled.warnings,
          model: cached.model,
          attempt: 1,
          cacheHit: true,
          creditsDeducted: cost,
          remainingBalance: ded.remaining,
        });
      }
    }
  }

  // Hosted rate limits
  const limits = await env.DB.prepare(
    `SELECT
       SUM(CASE WHEN user_hash = ? AND cache_hit = 0 AND is_repair = 0 AND engine = 'hosted' AND created_at >= datetime('now', '-1 hour') THEN 1 ELSE 0 END) AS user_hr,
       SUM(CASE WHEN cache_hit = 0 AND engine = 'hosted' AND created_at >= datetime('now', '-1 day') THEN 1 ELSE 0 END) AS global_day
     FROM ai_generation_logs
     WHERE created_at >= datetime('now', '-1 day')`
  )
    .bind(account.userHash)
    .first<{ user_hr: number | null; global_day: number | null }>();

  if (Number(limits?.user_hr ?? 0) >= MAX_USER_CALLS_PER_HOUR) {
    return jsonResp({ error: "rate_limit_exceeded", detail: "Hourly AI limit reached. Please try again shortly." }, 429);
  }
  if (Number(limits?.global_day ?? 0) >= MAX_GLOBAL_CALLS_PER_DAY) {
    return jsonResp({ error: "service_busy", detail: "Widget AI is temporarily at daily capacity." }, 503);
  }

  const { resolveAIConfig } = await import("../types");
  const result = await orchestrateHosted(
    {
      userHash: account.userHash,
      mode,
      prompt,
      baseSpec,
      capabilities,
      aiCfg: resolveAIConfig(env),
      cost,
    },
    {
      callModel: ({ model, affinityKey, systemPrompt, userPrompt }) =>
        runHostedV2Model(env, model, affinityKey, systemPrompt, userPrompt),
      deductCredits: (c) => deductAccountCredits(env, account.accountId, account.appleSub, c),
      onAttemptLog: (entry) => logV2AttemptAsync(env, ctx, account.accountId, entry),
    }
  );

  if (result.status === "done" && cacheEligible && promptHash) {
    const cacheWrite = env.DB.prepare(
      `INSERT OR REPLACE INTO ai_prompt_cache
        (prompt_hash, normalized_prompt, schema_version, response_json, model, hit_count, created_at, last_hit_at)
       VALUES (?, ?, 'v2', ?, ?, 0, datetime('now'), datetime('now'))`
    )
      .bind(
        promptHash,
        normalizePromptKey(prompt),
        JSON.stringify({ spec: result.spec, notice: result.notice }),
        result.model
      )
      .run()
      .catch(() => {});
    if (ctx?.waitUntil) ctx.waitUntil(cacheWrite);
  }

  return jsonResp(result, result.status === "done" ? 200 : result.code === "insufficient_credits" ? 402 : 422);
}

export async function handleGenerateContinueRoute(
  req: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  let account;
  try {
    account = await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const sessionId = typeof body.sessionId === "string" ? body.sessionId.trim() : "";
  const providerStatus = typeof body.providerStatus === "number" ? body.providerStatus : 200;
  if (!sessionId) return jsonResp({ error: "sessionId required" }, 400);

  const result = await continueByokSession(
    {
      sessionId,
      userHash: account.userHash,
      providerStatus,
      providerBody: body.providerBody,
    },
    createD1SessionStore(env),
    (entry) => logV2AttemptAsync(env, ctx, account.accountId, entry)
  );

  const status =
    result.status === "failed" && result.code === "session_not_found"
      ? 404
      : result.status === "failed"
        ? 422
        : 200;
  return jsonResp(result, status);
}

export async function handleGetTemplatesV2(
  url: URL,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  const category = (url.searchParams.get("category") || "").trim().slice(0, 64);
  const canonicalUrl = category
    ? `${url.origin}/v2/templates?category=${encodeURIComponent(category)}`
    : `${url.origin}/v2/templates`;
  const edgeCache = (caches as unknown as { default?: Cache }).default;
  const cacheKey = new Request(canonicalUrl, { method: "GET" });

  if (edgeCache) {
    const hit = await edgeCache.match(cacheKey).catch(() => undefined);
    if (hit) {
      const headers = new Headers(hit.headers);
      headers.set("x-edge-cache", "HIT");
      return new Response(hit.body, { status: hit.status, headers });
    }
  }

  const stmt = category
    ? env.DB.prepare(
        "SELECT id, title, category, description, family, spec_json, state_json, sort_order, updated_at FROM templates_v2 WHERE is_active = 1 AND category = ? ORDER BY sort_order ASC, id ASC"
      ).bind(category)
    : env.DB.prepare(
        "SELECT id, title, category, description, family, spec_json, state_json, sort_order, updated_at FROM templates_v2 WHERE is_active = 1 ORDER BY sort_order ASC, id ASC"
      );

  const { results } = await stmt.all<{
    id: string;
    title: string;
    category: string;
    description: string;
    family: string;
    spec_json: string;
    state_json: string;
    sort_order: number;
    updated_at: string;
  }>();

  const templates = (results || []).map((r) => ({
    id: r.id,
    title: r.title,
    category: r.category,
    description: r.description,
    family: r.family,
    spec: JSON.parse(r.spec_json),
    initialState: JSON.parse(r.state_json),
    sortOrder: r.sort_order,
    updatedAt: r.updated_at,
  }));

  const resp = jsonResp(
    { format: 2, templates },
    200,
    {
      "cache-control": "public, max-age=300, s-maxage=3600",
      "x-edge-cache": "MISS",
    }
  );
  if (edgeCache) {
    const putPromise = edgeCache.put(cacheKey, resp.clone()).catch(() => {});
    if (ctx?.waitUntil) ctx.waitUntil(putPromise);
    else await putPromise;
  }
  return resp;
}

export async function handleConvertV1Route(
  req: Request,
  env: Env
): Promise<Response> {
  let account;
  try {
    account = await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const rate = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM ai_generation_logs WHERE user_hash = ? AND mode = 'compile' AND created_at >= datetime('now', '-1 hour')"
  )
    .bind(account.userHash)
    .first<{ c: number }>();
  if (Number(rate?.c ?? 0) >= MAX_COMPILE_PER_HOUR) {
    return jsonResp({ error: "rate_limit_exceeded", detail: "Hourly compile limit reached." }, 429);
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const rawSpecField = body.spec;
  if (!rawSpecField || typeof rawSpecField !== "object" || Array.isArray(rawSpecField)) {
    return jsonResp({ error: "spec object required" }, 400);
  }
  const specField = rawSpecField as Record<string, unknown>;
  const isEnvelope = Boolean(specField.spec && typeof specField.spec === "object");
  const innerSpec = (isEnvelope ? specField.spec : specField) as Record<string, unknown>;
  const initialSnapshot = (
    body.initialSnapshot && typeof body.initialSnapshot === "object"
      ? body.initialSnapshot
      : isEnvelope && specField.initialSnapshot && typeof specField.initialSnapshot === "object"
        ? specField.initialSnapshot
        : undefined
  ) as Record<string, unknown> | undefined;
  const showcaseFamily = typeof body.showcaseFamily === "string"
    ? body.showcaseFamily
    : typeof specField.showcaseFamily === "string"
      ? specField.showcaseFamily
      : undefined;

  const { spec: converted, warnings: convWarnings } = convertV1ToV2({
    spec: innerSpec,
    initialSnapshot,
    showcaseFamily,
  });
  const compiled = compile(converted, {
    mode: "build",
    prompt: typeof innerSpec.title === "string" ? innerSpec.title : "Converted widget",
  });

  if (!compiled.ok) {
    return jsonResp({ ok: false, errors: compiled.errors }, 200);
  }

  return jsonResp({
    ok: true,
    spec: compiled.spec,
    state: compiled.state,
    warnings: [
      ...convWarnings.map((message) => ({ path: "convert", code: "convert_v1", message })),
      ...compiled.warnings,
    ],
  });
}

export async function handleGetDataRoute(
  req: Request,
  env: Env,
  ctx: ExecutionContext | undefined,
  kind: string,
  fetchImpl?: typeof fetch
): Promise<Response> {
  try {
    await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const url = new URL(req.url);
  try {
    const data = await executeServerAdapter(kind, url.searchParams, env, ctx, fetchImpl);
    return jsonResp(data, 200, {
      "cache-control": "private, max-age=300",
      "x-edge-cache": data.cached ? "HIT" : "MISS",
    });
  } catch (err) {
    if (err instanceof AdapterInputError) {
      return jsonResp({ error: "adapter_input_error", detail: err.message }, err.status);
    }
    if (err instanceof AdapterUpstreamError) {
      return jsonResp({ error: "adapter_upstream_error", detail: err.message }, err.status);
    }
    return jsonResp({ error: "adapter_error", detail: String((err as Error).message || err) }, 502);
  }
}

export async function handleInferSourceRoute(
  req: Request,
  env: Env,
  ctx?: ExecutionContext,
  options?: {
    runAI?: (args: { systemPrompt: string; userPrompt: string }) => Promise<{ content: string }>;
  }
): Promise<Response> {
  let account;
  try {
    account = await resolveAccountFromSession(env, req);
  } catch (err) {
    return jsonResp({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
  }

  const rate = await env.DB.prepare(
    "SELECT COUNT(*) AS c FROM ai_generation_logs WHERE user_hash = ? AND mode = 'infer' AND created_at >= datetime('now', '-1 hour')"
  )
    .bind(account.userHash)
    .first<{ c: number }>();
  if (Number(rate?.c ?? 0) >= MAX_INFER_PER_HOUR) {
    return jsonResp({ error: "rate_limit_exceeded", detail: "Hourly source inference limit reached." }, 429);
  }

  const rawBody = await req.text();
  if (new TextEncoder().encode(rawBody).length > MAX_INFER_SAMPLE_BYTES + 4_096) {
    return jsonResp({ error: "sample_too_large", detail: "Sample must be 8 KB or smaller." }, 413);
  }

  let parsedBody: unknown;
  try {
    parsedBody = JSON.parse(rawBody);
  } catch {
    return jsonResp({ error: "invalid_json", detail: "Request body must be valid JSON." }, 400);
  }

  const checked = InferSourceRequestSchema.safeParse(parsedBody);
  if (!checked.success) {
    return jsonResp({ error: "invalid_request", detail: checked.error.issues[0]?.message }, 400);
  }

  if (checked.data.sample && new TextEncoder().encode(checked.data.sample).length > MAX_INFER_SAMPLE_BYTES) {
    return jsonResp({ error: "sample_too_large", detail: "Sample must be 8 KB or smaller." }, 413);
  }

  const result = await inferSourceSchema(checked.data, env, options);

  // Store only an anonymized counter row — never user sample data.
  const logPromise = env.DB.prepare(
    `INSERT INTO ai_generation_logs
      (user_hash, mode, model, cache_hit, is_repair, prompt, response_json, latency_ms, schema_version, session_id, engine, attempt, format, error_codes, error_text)
     SELECT ?, 'infer', 'infer', 0, 0, '[infer-redacted]', '{}', 0, 'v2', ?, 'infer', 1, 2, NULL, NULL
     WHERE EXISTS (SELECT 1 FROM accounts WHERE id = ?)`
  )
    .bind(account.userHash, newSessionId(), account.accountId)
    .run()
    .catch(() => {});
  if (ctx?.waitUntil) ctx.waitUntil(logPromise);

  return jsonResp(result, 200);
}

export { addAccountPurchase, deductAccountCredits, resolveAccountFromSession, upsertIdentityAccount };
