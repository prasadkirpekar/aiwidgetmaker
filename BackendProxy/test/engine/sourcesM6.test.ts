import { describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { signSessionToken } from "../../src/auth";
import { compile } from "../../src/engine/compile";
import { CapabilitiesSchema, type Capabilities } from "../../src/engine/schema";
import { handleGetDataRoute, handleInferSourceRoute } from "../../src/engine/v2Routes";
import { AdapterInputError, executeServerAdapter } from "../../src/sources/adapters";
import { weatherAdapter } from "../../src/sources/adapters/weather";
import { inferFieldsDeterministic, inferSourceSchema } from "../../src/sources/infer";
import weatherManifest from "../../src/sources/manifests/weather.json";
import type { Env } from "../../src/types";

const SESSION_SECRET = "test-secret-m6-sources-only";

function makeMockEnv(options: { inferCount?: number } = {}) {
  const logs: Array<{ mode: string; sql: string; bound: unknown[] }> = [];
  const env: Env = {
    SESSION_SECRET,
    DB: {
      prepare(sql: string) {
        let bound: unknown[] = [];
        return {
          bind(...values: unknown[]) {
            bound = values;
            return this;
          },
          async first<T>() {
            if (sql.includes("FROM identities")) {
              return { account_id: "acct-m6", credits: 20 } as unknown as T;
            }
            if (sql.includes("FROM accounts WHERE id = ?")) {
              return { id: "acct-m6", credits: 20 } as unknown as T;
            }
            if (sql.includes("mode = 'infer'")) {
              return { c: options.inferCount ?? 0 } as unknown as T;
            }
            return null;
          },
          async all<T>() {
            return { results: [] as T[] };
          },
          async run() {
            if (sql.includes("INSERT INTO ai_generation_logs")) {
              logs.push({
                mode: "infer",
                sql,
                bound,
              });
            }
            return { meta: { changes: 1 } };
          },
        };
      },
    },
    AI: { async run() { return {}; } },
  };
  return { env, logs };
}

function makeMockWeatherFetch(): typeof fetch {
  return (async (url: string | URL | Request) => {
    const u = String(url);
    if (u.includes("geocoding-api.open-meteo.com")) {
      return new Response(
        JSON.stringify({
          results: [{ name: "Tokyo", country: "Japan", latitude: 35.6895, longitude: 139.6917 }],
        }),
        { status: 200, headers: { "content-type": "application/json" } }
      );
    }
    return new Response(
      JSON.stringify({
        current: { temperature_2m: 18, wind_speed_10m: 3.0, weather_code: 1 },
        hourly: {
          time: [
            "2026-12-24T09:00",
            "2026-12-24T10:00",
            "2026-12-24T11:00",
            "2026-12-24T12:00",
            "2026-12-24T13:00",
            "2026-12-24T14:00",
            "2026-12-24T15:00",
            "2026-12-24T16:00",
          ],
          temperature_2m: [18, 19, 20, 21, 20, 19, 17, 16],
          precipitation_probability: [10, 10, 20, 30, 15, 10, 5, 5],
          uv_index: [3.2, 4.0, 4.5, 4.1, 3.0, 1.8, 0.7, 0.1],
        },
      }),
      { status: 200, headers: { "content-type": "application/json" } }
    );
  }) as unknown as typeof fetch;
}

describe("M6 server data adapter framework (/v1/data/<kind>)", () => {
  it("weather adapter geocodes place and populates all manifest fields", async () => {
    const { env } = makeMockEnv();
    const res = await executeServerAdapter(
      "weather",
      new URLSearchParams("place=Tokyo"),
      env,
      undefined,
      makeMockWeatherFetch()
    );
    expect(res.ok).toBe(true);
    expect(res.kind).toBe("weather");
    expect(res.meta?.place).toBe("Tokyo, Japan");

    for (const f of weatherManifest.fields) {
      expect(Object.prototype.hasOwnProperty.call(res.fields, f.name)).toBe(true);
    }
    expect(res.fields.tempC).toBe(18);
    expect(res.fields.tempF).toBe(64);
    expect(res.fields.condition).toBe("Partly Cloudy");
    expect((res.fields.hourlyTemps as number[]).length).toBe(8);
    expect((res.fields.hourlyLabels as string[]).length).toBe(8);
  });

  it("weather adapter rejects 'device' without coords and invalid lat/lon", () => {
    expect(() => weatherAdapter.normalizeCacheKey(new URLSearchParams("place=device"))).toThrow(AdapterInputError);
    expect(() => weatherAdapter.normalizeCacheKey(new URLSearchParams("lat=999&lon=0"))).toThrow(AdapterInputError);
    expect(weatherAdapter.normalizeCacheKey(new URLSearchParams("lat=35.6895&lon=139.6917"))).toBe("lat=35.69&lon=139.69");
  });

  it("GET /v1/data/weather enforces auth, serves 200 with JWT, and returns 404 for unknown kind", async () => {
    const { env } = makeMockEnv();
    const unauth = await handleGetDataRoute(
      new Request("https://api.aiwidgetmaker.app/v1/data/weather?place=Tokyo"),
      env,
      undefined,
      "weather",
      makeMockWeatherFetch()
    );
    expect(unauth.status).toBe(401);

    const token = await signSessionToken("test-user-m6", SESSION_SECRET);
    const okResp = await handleGetDataRoute(
      new Request("https://api.aiwidgetmaker.app/v1/data/weather?place=Tokyo", {
        headers: { Authorization: `Bearer ${token}` },
      }),
      env,
      undefined,
      "weather",
      makeMockWeatherFetch()
    );
    expect(okResp.status).toBe(200);
    const body = (await okResp.json()) as { ok: boolean; fields: { tempC: number } };
    expect(body.ok).toBe(true);
    expect(body.fields.tempC).toBe(18);

    const missingResp = await handleGetDataRoute(
      new Request("https://api.aiwidgetmaker.app/v1/data/unknown?place=Tokyo", {
        headers: { Authorization: `Bearer ${token}` },
      }),
      env,
      undefined,
      "unknown",
      makeMockWeatherFetch()
    );
    expect(missingResp.status).toBe(404);
  });
});

describe("M6 POST /v1/sources/infer", () => {
  it("infers REST ODPT colon keys with bracket JSONPaths and scrubs sensitive keys", () => {
    const sample = JSON.stringify([
      {
        "odpt:delay": 120,
        "odpt:trainInformationStatus": "Delayed",
        "acl:consumerKey": "SHOULD_BE_IGNORED",
        updatedAt: "2026-12-24T05:00:00Z",
      },
    ]);
    const out = inferFieldsDeterministic({ kind: "rest", sample, readOnly: true });
    expect(out.fields.some((f) => f.path === "$[0]['odpt:delay']" && f.name === "delay" && f.type === "number")).toBe(true);
    expect(out.fields.some((f) => f.path === "$[0]['odpt:trainInformationStatus']" && f.type === "text")).toBe(true);
    expect(out.fields.some((f) => f.path === "$[0].updatedAt" && f.type === "date")).toBe(true);
    expect(out.fields.some((f) => f.path.includes("consumerKey"))).toBe(false);
    expect(out.writes).toEqual([]);
  });

  it("infers RSS standard fields and separates MCP read vs write tools", () => {
    const rss = inferFieldsDeterministic({
      kind: "rss",
      sample: "<rss><channel><title>Tech Feed</title></channel></rss>",
      readOnly: true,
    });
    expect(rss.fields.some((f) => f.name === "feedTitle" && f.samplePreview === "Tech Feed")).toBe(true);
    expect(rss.fields.some((f) => f.name === "titles" && f.type === "list")).toBe(true);

    const mcpReadOnly = inferFieldsDeterministic({
      kind: "mcp",
      tools: [
        { name: "get_open_prs", description: "List open pull requests" },
        { name: "rerun_failed_jobs", description: "Re-run failed CI jobs", isWrite: true },
      ],
      readOnly: true,
    });
    expect(mcpReadOnly.fields.length).toBe(1);
    expect(mcpReadOnly.writes.length).toBe(0);

    const mcpReadWrite = inferFieldsDeterministic({
      kind: "mcp",
      tools: [
        { name: "get_open_prs", description: "List open pull requests" },
        { name: "rerun_failed_jobs", description: "Re-run failed CI jobs", isWrite: true },
      ],
      readOnly: false,
    });
    expect(mcpReadWrite.writes.length).toBe(1);
    expect(mcpReadWrite.writes[0].name).toBe("rerun_failed_jobs");
  });

  it("applies validated AI renames and falls back transparently on AI errors", async () => {
    const { env } = makeMockEnv();
    const sample = JSON.stringify([{ "odpt:delay": 120 }]);

    const renamed = await inferSourceSchema(
      { kind: "rest", name: "My REST API", sample, useAI: true },
      env,
      {
        runAI: async () => ({
          content: JSON.stringify({
            suggestedName: "Tokyo Metro ODPT",
            renames: [
              { path: "$[0]['odpt:delay']", name: "delaySeconds" },
              { path: "$.nonExistent", name: "hallucinated" },
            ],
          }),
        }),
      }
    );
    expect(renamed.suggestedName).toBe("Tokyo Metro ODPT");
    expect(renamed.fields[0].name).toBe("delaySeconds");
    expect(renamed.fields.some((f) => f.name === "hallucinated")).toBe(false);

    const fallback = await inferSourceSchema(
      { kind: "rest", name: "My REST API", sample, useAI: true },
      env,
      {
        runAI: async () => {
          throw new Error("gateway_429_2045");
        },
      }
    );
    expect(fallback.ok).toBe(true);
    expect(fallback.fields[0].name).toBe("delay");
  });

  it("enforces 401, 413 (>8KB sample), 429 rate limit, and logs redacted row", async () => {
    const { env, logs } = makeMockEnv();
    const token = await signSessionToken("test-user-m6", SESSION_SECRET);

    const unauth = await handleInferSourceRoute(
      new Request("https://api.aiwidgetmaker.app/v1/sources/infer", {
        method: "POST",
        body: JSON.stringify({ kind: "rest", sample: '{"a":1}' }),
      }),
      env
    );
    expect(unauth.status).toBe(401);

    const oversized = await handleInferSourceRoute(
      new Request("https://api.aiwidgetmaker.app/v1/sources/infer", {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
        body: JSON.stringify({ kind: "rest", sample: JSON.stringify({ big: "x".repeat(9000) }) }),
      }),
      env
    );
    expect(oversized.status).toBe(413);

    const ok = await handleInferSourceRoute(
      new Request("https://api.aiwidgetmaker.app/v1/sources/infer", {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
        body: JSON.stringify({ kind: "rest", sample: '{"tempC":21}', useAI: false }),
      }),
      env
    );
    expect(ok.status).toBe(200);
    expect(logs.length).toBe(1);
    expect(logs[0].sql).toContain("'[infer-redacted]'");
    expect(logs[0].sql).toContain("'{}'");
    expect(JSON.stringify(logs[0].bound)).not.toContain("tempC");

    const rateEnv = makeMockEnv({ inferCount: 30 }).env;
    const limited = await handleInferSourceRoute(
      new Request("https://api.aiwidgetmaker.app/v1/sources/infer", {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "content-type": "application/json" },
        body: JSON.stringify({ kind: "rest", sample: '{"a":1}', useAI: false }),
      }),
      rateEnv
    );
    expect(limited.status).toBe(429);
  });
});

describe("M6 custom source confirmWrite & eval cases schema", () => {
  const baseSpec = {
    format: 2,
    id: "w-gh-mcp-test",
    title: "GitHub CI",
    family: "medium",
    style: { theme: "obsidian", accent: "mint" },
    state: [
      { key: "openPrs", type: "number", initial: 3, from: { source: "gh", field: "openPrs" } },
    ],
    sources: [{ id: "gh", kind: "src_gh_mcp", refresh: "15min" }],
    layout: {
      shell: "heroMetric",
      slots: {
        primary: { type: "text", content: "{openPrs} PRs", style: "metric" },
        actions: {
          type: "actionButton",
          label: "Rerun CI",
          action: { type: "confirmWrite", source: "gh", write: "rerun_failed_jobs" },
        },
      },
    },
  };

  it("allows confirmWrite when declared in custom.writes and rejects when omitted", () => {
    const rwCaps: Capabilities = {
      platform: "ios",
      sources: { weather: "available" },
      custom: [
        {
          id: "src_gh_mcp",
          kind: "mcp",
          name: "GitHub MCP",
          fields: [{ name: "openPrs", type: "number" }],
          writes: [{ name: "rerun_failed_jobs", description: "Re-run failed CI workflow" }],
        },
      ],
    };
    const ok = compile(baseSpec, { mode: "build", prompt: "GitHub PRs", capabilities: rwCaps });
    expect(ok.ok).toBe(true);

    const roCaps: Capabilities = {
      ...rwCaps,
      custom: [{ ...rwCaps.custom[0], writes: [] }],
    };
    const rejected = compile(baseSpec, { mode: "build", prompt: "GitHub PRs", capabilities: roCaps });
    expect(rejected.ok).toBe(false);
    if (!rejected.ok) {
      expect(rejected.errors.some((e) => e.code === "unknown_field")).toBe(true);
    }
  });

  it("validates every capabilities block in eval/cases/m6-sources.json", () => {
    const raw = JSON.parse(
      readFileSync(resolve(import.meta.dir, "../../eval/cases/m6-sources.json"), "utf8")
    ) as { cases: Array<{ id: string; capabilities?: unknown; steps?: Array<{ capabilities?: unknown }> }> };
    expect(raw.cases.length).toBe(12);
    for (const c of raw.cases) {
      if (c.capabilities) {
        expect(CapabilitiesSchema.safeParse(c.capabilities).success).toBe(true);
      }
      for (const s of c.steps ?? []) {
        if (s.capabilities) {
          expect(CapabilitiesSchema.safeParse(s.capabilities).success).toBe(true);
        }
      }
    }
  });

  it("inferSourceSchema invokes env.AI.run via runHostedV2Model with Haiku 4.5 and AIRenameResponseSchema", async () => {
    const calls: Array<{ model: string; input: Record<string, unknown> }> = [];
    const { env } = makeMockEnv();
    env.AI = {
      async run(model: string, input: Record<string, unknown>) {
        calls.push({ model, input });
        return {
          content: [
            {
              type: "tool_use",
              id: "toolu_infer",
              name: "emit_widget",
              input: {
                suggestedName: "Bing Wallpaper",
                renames: [{ path: "$.images[0].url", name: "imageUrl" }],
              },
            },
          ],
        };
      },
    };

    const res = await inferSourceSchema(
      {
        kind: "rest",
        name: "Bing",
        sample: JSON.stringify({ images: [{ url: "https://bing.com/a.jpg" }] }),
        useAI: true,
      },
      env
    );

    expect(calls.length).toBe(1);
    expect(calls[0].model).toBe("anthropic/claude-haiku-4-5");
    const sysBlocks = calls[0].input.system as Array<{ type: string; text: string; cache_control?: unknown }>;
    expect(Array.isArray(sysBlocks)).toBe(true);
    expect(sysBlocks[0].type).toBe("text");
    expect(sysBlocks[0].text.length).toBeGreaterThan(20);
    expect(sysBlocks[0].cache_control).toEqual({ type: "ephemeral" });
    const msgs = calls[0].input.messages as Array<{ role: string; content: string }>;
    expect(msgs[0].role).toBe("user");
    expect(JSON.parse(msgs[0].content).kind).toBe("rest");
    const tool = (calls[0].input.tools as Array<{ input_schema: { required?: string[] }; cache_control?: unknown }>)[0];
    expect(tool.input_schema.required).toEqual(["suggestedName", "renames"]);
    expect(tool.cache_control).toEqual({ type: "ephemeral" });
    expect(res.suggestedName).toBe("Bing Wallpaper");
    expect(res.fields.some((f) => f.name === "imageUrl")).toBe(true);
  });

  it("inferSourceSchema skips AI when SOURCE_INFER_AI_ENABLED is false", async () => {
    let aiCalled = false;
    const { env } = makeMockEnv();
    env.SOURCE_INFER_AI_ENABLED = "false";
    env.AI = {
      async run() {
        aiCalled = true;
        return {};
      },
    };
    const res = await inferSourceSchema(
      {
        kind: "rest",
        name: "Test",
        sample: JSON.stringify({ temp: 22 }),
        useAI: true,
      },
      env
    );
    expect(aiCalled).toBe(false);
    expect(res.ok).toBe(true);
    expect(res.fields.length).toBeGreaterThan(0);
  });
});
