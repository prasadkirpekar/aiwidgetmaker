// AIWidgetMaker Widget AI proxy — Cloudflare Worker (D1 + AI Gateway Unified Billing + Sign in with Apple).
// Cost optimizations:
//   1. Exact/normalized D1 prompt cache (ai_prompt_cache) for new unlinked widget builds
//   2. Server-side static system prompts (PROMPT_BUILD_V2 / PROMPT_EDIT_V2 / PROMPT_REPAIR_V2)
//   3. Cloudflare AI Gateway routing configured via Worker env vars (AI_GATEWAY_ID,
//      AI_PRIMARY_MODEL, AI_FAST_EDIT_MODEL, AI_FALLBACK_MODEL, AI_SAFETY_FALLBACK_MODEL)
//   4. Server-side auto-normalizer fixing minor LLM quirks before returning or caching
//   5. Async generation logging to D1 (ai_generation_logs) via ctx.waitUntil
// Personal Calendar/Reminders data and BYOK keys are never stored.
// Bindings:
//   - DB: D1 database (aiwidgetmaker-db)
//   - AI: Cloudflare Workers AI / AI Gateway binding
//   - SESSION_SECRET: Secret text used to sign/verify HS256 session JWTs

import { buildCapabilityManifest, buildWidgetJsonSchema } from "./schemaManifest";
import {
  COST,
  MAX_GLOBAL_CALLS_PER_DAY,
  MAX_REPAIRS_PER_DAY,
  MAX_REPAIRS_PER_HOUR,
  MAX_USER_CALLS_PER_HOUR,
  PACK_CREDITS,
  SCHEMA_VERSION,
  STARTER_CREDITS,
  resolveAIConfig,
  resolveRemoteConfig,
  type Env,
  type ExecutionContext,
} from "./types";
import {
  PROMPT_BUILD_V2,
  PROMPT_EDIT_V2,
  PROMPT_REFRESH_V1,
  PROMPT_REPAIR_V2,
  isCacheableWidgetJSON,
  isSimpleEdit,
  normalizePrompt,
} from "./prompts";
import {
  sha256Hex,
  signSessionToken,
  verifyAppleIdentityToken,
  verifySessionToken,
  verifyStoreKitJWS,
} from "./auth";
import { runAIModel } from "./ai";
import { normalizeWidgetResponse } from "./normalize";
import { checkCriticalDesignIssues, checkDesignWarnings } from "./designCheck";
import { validateWidgetSpecObject } from "./validate";
import {
  handleAASA,
  handleConnectorRedirect,
  handleCreateImport,
  handleGetImport,
  handleOpenAIAppsChallenge,
  handleOpenLandingPage,
} from "./imports";
import { handleMCP } from "./mcp";
import {
  addAccountPurchase,
  deductAccountCredits,
  deleteAccountCompletely,
  resolveAccountFromSession,
  upsertIdentityAccount,
} from "./accounts";
import {
  handleAuthSession,
  handleCompileRoute,
  handleConvertV1Route,
  handleGenerateContinueRoute,
  handleGenerateRoute,
  handleGetAIConfig,
  handleGetDataRoute,
  handleGetTemplatesV2,
  handleInferSourceRoute,
} from "./engine/v2Routes";

function json(obj: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(obj), {
    status,
    headers: { "content-type": "application/json", ...extraHeaders },
  });
}


function logGenerationAsync(
  env: Env,
  ctx: ExecutionContext | undefined,
  entry: {
    appleSub: string;
    userHash: string;
    mode: string;
    model: string;
    cacheHit: boolean;
    isRepair: boolean;
    prompt: string;
    enhancedPrompt?: string | null;
    responseJson: string;
    latencyMs: number;
  }
): void {
  const promise = env.DB.prepare(
    `INSERT INTO ai_generation_logs
      (user_hash, mode, model, cache_hit, is_repair, prompt, enhanced_prompt, response_json, latency_ms, schema_version)
     SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
     WHERE EXISTS (SELECT 1 FROM users WHERE apple_sub = ?)`
  )
    .bind(
      entry.userHash,
      entry.mode,
      entry.model,
      entry.cacheHit ? 1 : 0,
      entry.isRepair ? 1 : 0,
      entry.prompt.slice(0, 500),
      entry.enhancedPrompt ? entry.enhancedPrompt.slice(0, 500) : null,
      entry.responseJson.slice(0, 16000),
      Math.max(0, Math.round(entry.latencyMs)),
      SCHEMA_VERSION,
      entry.appleSub
    )
    .run()
    .catch(() => {});
  if (ctx?.waitUntil) {
    ctx.waitUntil(promise);
  }
}

export default {
  async fetch(req: Request, env: Env, ctx?: ExecutionContext): Promise<Response> {
    const url = new URL(req.url);

    // Public: Universal Links AASA & OpenAI domain verification
    if (req.method === "GET" && url.pathname === "/.well-known/apple-app-site-association") {
      return handleAASA();
    }
    if (req.method === "GET" && url.pathname === "/.well-known/openai-apps-challenge") {
      return handleOpenAIAppsChallenge(env);
    }

    // Public: Stateless Streamable HTTP MCP server (ChatGPT & Claude)
    if (url.pathname === "/mcp" || url.pathname === "/mcp/") {
      return handleMCP(req, env, ctx);
    }

    // Public: Short-lived widget import API + Universal Link web fallback page
    if (req.method === "POST" && (url.pathname === "/v1/imports" || url.pathname === "/v1/imports/")) {
      return handleCreateImport(req, env, ctx);
    }
    if (req.method === "GET" && url.pathname.startsWith("/v1/imports/")) {
      const id = decodeURIComponent(url.pathname.slice("/v1/imports/".length)).replace(/\/+$/, "");
      return handleGetImport(env, id);
    }
    if (req.method === "GET" && url.pathname.startsWith("/open/")) {
      const id = decodeURIComponent(url.pathname.slice("/open/".length)).replace(/\/+$/, "");
      return handleOpenLandingPage(env, id);
    }
    if (req.method === "GET" && (url.pathname === "/claude" || url.pathname === "/claude/")) {
      return handleConnectorRedirect(env, "claude");
    }
    if (req.method === "GET" && (url.pathname === "/chatgpt" || url.pathname === "/chatgpt/")) {
      return handleConnectorRedirect(env, "chatgpt");
    }
    if (req.method === "GET" && (url.pathname === "/gemini" || url.pathname === "/gemini/")) {
      return handleConnectorRedirect(env, "gemini");
    }

    // Public: health
    if (req.method === "GET" && url.pathname === "/health") {
      const aiCfg = resolveAIConfig(env);
      return json({
        ok: true,
        service: "aiwidgetmaker-api",
        db: Boolean(env.DB),
        ai: Boolean(env.AI),
        auth: Boolean(env.SESSION_SECRET),
        schemaVersion: SCHEMA_VERSION,
        engineFormat: 2,
        gateway: aiCfg.gatewayId,
        models: {
          primary: aiCfg.primary,
          fastEdit: aiCfg.fastEdit,
          fallback: aiCfg.fallback,
          safetyFallback: aiCfg.safetyFallback,
        },
        guardrails: {
          maxUserPerHour: MAX_USER_CALLS_PER_HOUR,
          maxRepairsPerHour: MAX_REPAIRS_PER_HOUR,
          maxGlobalPerDay: MAX_GLOBAL_CALLS_PER_DAY,
        },
      });
    }

    // Public: Engine v2 AI config (providers, 3-tier models, icons, fonts, manifests)
    if (req.method === "GET" && url.pathname === "/v1/ai/config") {
      return handleGetAIConfig(url, env);
    }

    // Public: Engine v2 platform-neutral auth session exchange
    if (req.method === "POST" && url.pathname === "/v1/auth/session") {
      return handleAuthSession(req, env);
    }

    // Public: Engine v2 templates (edge-cached, all 142 migrated v2 specs)
    if (req.method === "GET" && url.pathname === "/v2/templates") {
      return handleGetTemplatesV2(url, env, ctx);
    }

    // Engine v2 routes (authenticated via Bearer session JWT)
    if (req.method === "POST" && url.pathname === "/v1/convert") {
      return handleConvertV1Route(req, env);
    }
    if (req.method === "POST" && url.pathname === "/v1/compile") {
      return handleCompileRoute(req, env, ctx);
    }
    if (req.method === "POST" && url.pathname === "/v1/generate") {
      return handleGenerateRoute(req, env, ctx);
    }
    if (req.method === "POST" && url.pathname === "/v1/generate/continue") {
      return handleGenerateContinueRoute(req, env, ctx);
    }
    if (req.method === "POST" && url.pathname === "/v1/sources/infer") {
      return handleInferSourceRoute(req, env, ctx);
    }
    if (req.method === "GET" && url.pathname.startsWith("/v1/data/")) {
      const kind = decodeURIComponent(url.pathname.slice("/v1/data/".length)).replace(/\/+$/, "");
      return handleGetDataRoute(req, env, ctx, kind);
    }

    // Public: Draft 2020-12 JSON Schema & runtime capability manifest
    if (req.method === "GET" && url.pathname === "/v1/schema") {
      return json(buildWidgetJsonSchema(), 200, {
        "cache-control": "public, max-age=300, s-maxage=3600",
      });
    }
    if (req.method === "GET" && url.pathname === "/v1/schema/manifest") {
      return json(buildCapabilityManifest(), 200, {
        "cache-control": "public, max-age=300, s-maxage=3600",
      });
    }

    // Public: edge-cached templates (1-hour caches.default + normalized key)
    if (req.method === "GET" && url.pathname === "/v1/templates") {
      const category = (url.searchParams.get("category") || "").trim().slice(0, 64);
      const canonicalUrl = category
        ? `${url.origin}/v1/templates?category=${encodeURIComponent(category)}`
        : `${url.origin}/v1/templates`;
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
            "SELECT id, title, category, description, spec_json, sort_order, updated_at FROM templates WHERE is_active = 1 AND category = ? ORDER BY sort_order ASC, id ASC"
          ).bind(category)
        : env.DB.prepare(
            "SELECT id, title, category, description, spec_json, sort_order, updated_at FROM templates WHERE is_active = 1 ORDER BY sort_order ASC, id ASC"
          );
      const { results } = await stmt.all<{
        id: string;
        title: string;
        category: string;
        description: string;
        spec_json: string;
        sort_order: number;
        updated_at: string;
      }>();
      const templates = (results || []).map((r) => ({
        id: r.id,
        title: r.title,
        category: r.category,
        description: r.description,
        spec: JSON.parse(r.spec_json),
        sortOrder: r.sort_order,
        updatedAt: r.updated_at,
      }));
      const resp = json({ templates }, 200, {
        "cache-control": "public, max-age=300, s-maxage=3600",
        "x-edge-cache": "MISS",
      });
      if (edgeCache) {
        const putPromise = edgeCache.put(cacheKey, resp.clone()).catch(() => {});
        if (ctx?.waitUntil) {
          ctx.waitUntil(putPromise);
        } else {
          await putPromise;
        }
      }
      return resp;
    }

    // Public: Sign in with Apple exchange -> HMAC session JWT
    if (req.method === "POST" && url.pathname === "/v1/auth/apple") {
      if (!env.SESSION_SECRET) return json({ error: "auth_not_configured" }, 500);
      const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
      const identityToken = String(body.identityToken || "").trim();
      const rawNonce = body.rawNonce ? String(body.rawNonce).trim() : "";
      if (!identityToken) return json({ error: "identityToken required" }, 400);

      let applePayload: { sub: string };
      try {
        applePayload = await verifyAppleIdentityToken(identityToken, rawNonce);
      } catch (err) {
        return json({ error: "apple_auth_failed", detail: String((err as Error).message || err) }, 401);
      }

      const sub = applePayload.sub;
      const acct = await upsertIdentityAccount(env, "apple", sub);
      const sessionToken = await signSessionToken(sub, env.SESSION_SECRET);
      return json({
        sessionToken,
        userId: sub,
        balance: acct.balance,
        creditsGranted: acct.creditsGranted,
      });
    }

    // Protected routes require valid Bearer session JWT
    if (
      url.pathname === "/v1/credits/balance" ||
      url.pathname === "/v1/credits/verify-iap" ||
      url.pathname === "/v1/ai/execute" ||
      url.pathname === "/v1/auth/account"
    ) {
      let account;
      try {
        account = await resolveAccountFromSession(env, req);
      } catch (err) {
        return json({ error: "unauthorized", detail: String((err as Error).message || err) }, 401);
      }
      const sub = account.appleSub ?? account.tokenSub;

      if (req.method === "GET" && url.pathname === "/v1/credits/balance") {
        return json({ balance: account.balance, userId: sub });
      }

      if (req.method === "DELETE" && url.pathname === "/v1/auth/account") {
        // Logs contain prompt and generated widget content. Remove existing rows;
        // the insert path also checks that the account still exists to block late logs.
        await deleteAccountCompletely(env, account.accountId, account.appleSub, account.userHash);
        return json({ deleted: true });
      }

      if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
      const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;

      if (url.pathname === "/v1/credits/verify-iap") {
        const jws = String(body.signedTransactionInfo || "").trim();
        if (!jws) return json({ error: "signedTransactionInfo required" }, 400);

        let payload: Record<string, unknown>;
        try {
          payload = await verifyStoreKitJWS(jws);
        } catch (err) {
          return json({ error: "jws_verification_failed", detail: String((err as Error).message || err) }, 401);
        }

        const txId = String(payload.transactionId || "").trim();
        const productId = String(payload.productId || "").trim();
        const addedCredits = PACK_CREDITS[productId] || 0;
        if (!txId || !addedCredits) {
          return json({ error: "invalid_product_or_transaction", productId }, 400);
        }

        const { added, balance } = await addAccountPurchase(
          env,
          account.accountId,
          account.appleSub,
          "app_store",
          productId,
          txId,
          addedCredits
        );
        return json({
          verified: true,
          productId,
          transactionId: txId,
          added,
          balance,
        });
      }

      if (url.pathname === "/v1/ai/execute") {
        const startedAt = Date.now();
        const rawMode = typeof body.mode === "string" ? body.mode : "";
        const isRepair = rawMode === "repair";

        const rawPrompt = (typeof body.prompt === "string" ? body.prompt.trim() : "").slice(0, 800);
        const sources = Array.isArray(body.sources)
          ? body.sources
              .slice(0, 8)
              .map((s) => String(s).slice(0, 120))
              .filter((s) => s.length > 0)
          : [];
        const currentSpecJson = (
          typeof body.currentSpecJson === "string" ? body.currentSpecJson.trim() : ""
        ).slice(0, 8000);
        const rawError = (typeof body.rawError === "string" ? body.rawError.trim() : "").slice(0, 500);
        const rawOutput = (typeof body.rawOutput === "string" ? body.rawOutput : "").slice(0, 6000);

        let effectiveMode: "build" | "edit" | "repair" | "refresh";
        let systemPrompt: string;
        let userPrompt: string;

        const nowUTC = new Date().toISOString();
        if (rawMode === "repair") {
          effectiveMode = "repair";
          systemPrompt = PROMPT_REPAIR_V2;
          const origLine = rawPrompt ? `Original request: ${rawPrompt}\n` : "";
          userPrompt = `${origLine}Error: ${rawError || "Invalid JSON"}\n\nFix and output ONLY valid JSON:\n${rawOutput}`;
        } else if (rawMode === "edit") {
          effectiveMode = "edit";
          systemPrompt = PROMPT_EDIT_V2;
          const sourcesLine = sources.length > 0 ? `\nSources: ${sources.join(", ")}` : "";
          const specLine = currentSpecJson ? `\nCurrent spec: ${currentSpecJson}` : "";
          userPrompt = `Request: ${rawPrompt}${sourcesLine}${specLine}\nCurrent UTC: ${nowUTC}`;
        } else if (rawMode === "build") {
          effectiveMode = "build";
          systemPrompt = PROMPT_BUILD_V2;
          const sourcesLine = sources.length > 0 ? `\nSources: ${sources.join(", ")}` : "";
          userPrompt = `Request: ${rawPrompt}${sourcesLine}\nCurrent UTC: ${nowUTC}`;
        } else if (rawMode === "refresh") {
          effectiveMode = "refresh";
          systemPrompt = PROMPT_REFRESH_V1;
          const widgetTitle = (typeof body.widgetTitle === "string" ? body.widgetTitle.trim() : "").slice(0, 64);
          const rawPayload = String(body.rawPayload ?? body.userPrompt ?? "").trim().slice(0, 4000);
          userPrompt = rawPayload
            ? widgetTitle
              ? `Widget: ${widgetTitle}\nSource data:\n${rawPayload}`
              : rawPayload
            : "";
        } else {
          return json(
            { error: "invalid_mode", detail: "mode must be build, edit, repair, or refresh" },
            400
          );
        }

        const cost =
          effectiveMode === "repair"
            ? 0
            : effectiveMode === "build"
              ? COST.build
              : effectiveMode === "edit"
                ? COST.edit
                : COST.refresh;

        const logPromptText = rawPrompt || userPrompt;
        if (!userPrompt || (rawMode === "build" && !rawPrompt) || (rawMode === "edit" && !rawPrompt)) {
          return json({ error: "userPrompt required" }, 400);
        }
        if (!env.AI) return json({ error: "workers_ai_not_bound" }, 501);
        if (!resolveRemoteConfig(env).features.hostedAIEnabled) {
          return json(
            {
              error: "hosted_ai_disabled",
              detail: "Hosted Widget AI is temporarily paused. Update the app to use your own API key (BYOK) or MCP.",
            },
            503
          );
        }

        const balance = account.balance;
        if (cost > 0 && balance < cost) {
          return json({ error: "insufficient_credits", balance }, 402);
        }

        const userHash = (await sha256Hex(sub)).slice(0, 16);

        // 1. Exact/normalized D1 prompt cache for unlinked from-scratch builds.
        // Ignore the default "Local Storage (...)" context line sent by iOS on every build
        // (previously caused 0% D1 prompt cache hits since launch!).
        const hasExternalSources = sources.some((s) => !/^local storage\b/i.test(s.trim()));
        const cacheEligible =
          effectiveMode === "build" &&
          !isRepair &&
          !currentSpecJson &&
          !hasExternalSources &&
          rawPrompt.length > 0;
        const normalizedPrompt = cacheEligible ? normalizePrompt(rawPrompt) : "";
        const promptHash = cacheEligible
          ? await sha256Hex(`${SCHEMA_VERSION}:${normalizedPrompt}`)
          : "";

        if (cacheEligible && promptHash) {
          const cached = await env.DB.prepare(
            "SELECT response_json, model FROM ai_prompt_cache WHERE prompt_hash = ?"
          )
            .bind(promptHash)
            .first<{ response_json: string; model: string }>();
          if (cached && cached.response_json) {
            let remaining = balance;
            if (cost > 0) {
              const ded = await deductAccountCredits(env, account.accountId, account.appleSub, cost);
              if (!ded.ok) {
                return json({ error: "insufficient_credits" }, 402);
              }
              remaining = ded.remaining;
            }
            const hitUpdate = env.DB.prepare(
              "UPDATE ai_prompt_cache SET hit_count = hit_count + 1, last_hit_at = datetime('now') WHERE prompt_hash = ?"
            )
              .bind(promptHash)
              .run()
              .catch(() => {});
            if (ctx?.waitUntil) ctx.waitUntil(hitUpdate);
            logGenerationAsync(env, ctx, {
              appleSub: sub,
              userHash,
              mode: effectiveMode,
              model: cached.model,
              cacheHit: true,
              isRepair: false,
              prompt: logPromptText,
              responseJson: cached.response_json,
              latencyMs: Date.now() - startedAt,
            });
            return json({
              content: cached.response_json,
              model: cached.model,
              cacheHit: true,
              creditsDeducted: cost,
              remainingBalance: remaining,
            });
          }
        }

        // 2. D1 per-user rate limits, repair-loop protection, and global circuit breaker.
        const limits = await env.DB.prepare(
          `SELECT
            SUM(CASE WHEN user_hash = ? AND cache_hit = 0 AND created_at >= datetime('now', '-1 hour') THEN 1 ELSE 0 END) AS user_hr,
            SUM(CASE WHEN user_hash = ? AND is_repair = 1 AND created_at >= datetime('now', '-1 hour') THEN 1 ELSE 0 END) AS rep_hr,
            SUM(CASE WHEN user_hash = ? AND is_repair = 1 AND created_at >= datetime('now', '-1 day') THEN 1 ELSE 0 END) AS rep_day,
            SUM(CASE WHEN user_hash = ? AND is_repair = 0 AND cache_hit = 0 AND created_at >= datetime('now', '-10 minutes') THEN 1 ELSE 0 END) AS recent_paid,
            SUM(CASE WHEN cache_hit = 0 AND created_at >= datetime('now', '-1 day') THEN 1 ELSE 0 END) AS global_day
          FROM ai_generation_logs
          WHERE created_at >= datetime('now', '-1 day')`
        )
          .bind(userHash, userHash, userHash, userHash)
          .first<{
            user_hr: number | null;
            rep_hr: number | null;
            rep_day: number | null;
            recent_paid: number | null;
            global_day: number | null;
          }>();
        const userHr = Number(limits?.user_hr || 0);
        const repHr = Number(limits?.rep_hr || 0);
        const repDay = Number(limits?.rep_day || 0);
        const recentPaid = Number(limits?.recent_paid || 0);
        const globalDay = Number(limits?.global_day || 0);

        if (isRepair && (recentPaid < 1 || repHr >= MAX_REPAIRS_PER_HOUR || repDay >= MAX_REPAIRS_PER_DAY)) {
          return json({ error: "rate_limit_exceeded", detail: "Please wait a moment before retrying." }, 429);
        }
        if (userHr >= MAX_USER_CALLS_PER_HOUR) {
          return json({ error: "rate_limit_exceeded", detail: "Hourly AI limit reached. Please try again shortly." }, 429);
        }
        if (globalDay >= MAX_GLOBAL_CALLS_PER_DAY) {
          return json({ error: "service_busy", detail: "Widget AI is temporarily at daily capacity. Please try again later." }, 503);
        }

        // 3. Smart tiered model routing via AI Gateway (models from env vars with defaults).
        const aiCfg = resolveAIConfig(env);
        let primaryModel: string;
        let affinityKey: string;
        if (effectiveMode === "repair") {
          primaryModel = aiCfg.primary;
          affinityKey = `aiwm-${SCHEMA_VERSION}-repair`;
        } else if (effectiveMode === "edit" && isSimpleEdit(rawPrompt)) {
          primaryModel = aiCfg.fastEdit;
          affinityKey = `aiwm-${SCHEMA_VERSION}-edit-fast`;
        } else if (effectiveMode === "edit") {
          primaryModel = aiCfg.primary;
          affinityKey = `aiwm-${SCHEMA_VERSION}-edit`;
        } else if (effectiveMode === "build") {
          primaryModel = aiCfg.primary;
          affinityKey = `aiwm-${SCHEMA_VERSION}-build`;
        } else {
          primaryModel = aiCfg.fastEdit;
          affinityKey = `aiwm-${SCHEMA_VERSION}-refresh`;
        }

        // 4. Call AI Gateway with env-configured fallback chain, normalize, then validate BEFORE charging!
        const { content: rawContent, model } = await runAIModel(
          env,
          primaryModel,
          affinityKey,
          systemPrompt,
          userPrompt,
          true
        );
        let content = normalizeWidgetResponse(rawContent, effectiveMode, rawPrompt);
        let repairAttempted = false;
        let validationErrors: string[] = [];

        if (effectiveMode === "build" || effectiveMode === "repair") {
          const checkValid = (jsonText: string): string[] => {
            try {
              const p = JSON.parse(jsonText) as Record<string, unknown>;
              if (!p || typeof p !== "object" || !p.spec) return ["Response JSON must contain 'spec'."];
              return validateWidgetSpecObject(p.spec);
            } catch (e) {
              return [`Invalid JSON: ${(e as Error).message}`];
            }
          };
          validationErrors = checkValid(content);

          // Server-side 0-credit schema repair pass before ever returning broken JSON or deducting a credit.
          if (validationErrors.length > 0 && effectiveMode === "build") {
            repairAttempted = true;
            try {
              const repairUserPrompt = `Original request: ${rawPrompt}\nErrors:\n${validationErrors.slice(0, 6).map((e) => `- ${e}`).join("\n")}\n\nFix and output ONLY valid JSON:\n${content}`;
              const rep = await runAIModel(env, aiCfg.primary, `aiwm-${SCHEMA_VERSION}-repair`, PROMPT_REPAIR_V2, repairUserPrompt, true);
              const normRep = normalizeWidgetResponse(rep.content, effectiveMode, rawPrompt);
              const repErrs = checkValid(normRep);
              if (repErrs.length === 0) {
                content = normRep;
                validationErrors = [];
              }
            } catch {
              // Fall through to 422 refund protection below.
            }
          }

          if (validationErrors.length > 0 && effectiveMode === "build") {
            console.log(JSON.stringify({
              event: "ai_execute",
              mode: effectiveMode,
              model,
              valid: false,
              repairAttempted,
              polishAttempted: false,
              cacheHit: false,
              latencyMs: Date.now() - startedAt,
              errorSample: validationErrors[0]?.slice(0, 160),
            }));
            return json(
              {
                error: "generation_failed",
                detail: validationErrors.slice(0, 3).join("; "),
                creditsDeducted: 0,
              },
              422
            );
          }
        }

        let remaining = balance;
        if (cost > 0) {
          const ded = await deductAccountCredits(env, account.accountId, account.appleSub, cost);
          if (!ded.ok) {
            return json({ error: "insufficient_credits" }, 402);
          }
          remaining = ded.remaining;
        }

        // 4. Populate D1 cache asynchronously for validated single-pass builds.
        if (cacheEligible && promptHash && isCacheableWidgetJSON(content) && validationErrors.length === 0) {
          const cacheWrite = env.DB.prepare(
            `INSERT OR REPLACE INTO ai_prompt_cache
              (prompt_hash, normalized_prompt, schema_version, response_json, model, hit_count, created_at, last_hit_at)
             VALUES (?, ?, ?, ?, ?, 0, datetime('now'), datetime('now'))`
          )
            .bind(promptHash, normalizedPrompt, SCHEMA_VERSION, content, model)
            .run()
            .catch(() => {});
          if (ctx?.waitUntil) ctx.waitUntil(cacheWrite);
        }

        console.log(JSON.stringify({
          event: "ai_execute",
          mode: effectiveMode,
          model,
          valid: validationErrors.length === 0,
          repairAttempted,
          cacheHit: false,
          latencyMs: Date.now() - startedAt,
        }));

        // 5. Async generation log for analytics / future fine-tuning dataset.
        logGenerationAsync(env, ctx, {
          appleSub: sub,
          userHash,
          mode: effectiveMode,
          model,
          cacheHit: false,
          isRepair,
          prompt: logPromptText,
          enhancedPrompt: null,
          responseJson: content,
          latencyMs: Date.now() - startedAt,
        });

        return json({
          content,
          model,
          cacheHit: false,
          creditsDeducted: cost,
          remainingBalance: remaining,
        });
      }
    }

    return json({ error: "not_found" }, 404);
  },
};
