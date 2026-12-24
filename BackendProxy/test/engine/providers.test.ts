import { describe, expect, it } from "bun:test";
import { buildPublicAIConfig } from "../../src/engine/config";
import { buildProviderRelayRequest, extractProviderOutput, runHostedV2Model } from "../../src/engine/providers";
import { isStyleOnlyEdit, selectHostedModel } from "../../src/engine/routing";
import { resolveAIConfig, type Env } from "../../src/types";

describe("routing", () => {
  it("strictly allowlists style-only edits", () => {
    expect(isStyleOnlyEdit("Change theme to obsidian and font to serif")).toBe(true);
    expect(isStyleOnlyEdit("Make accent amber")).toBe(true);
    expect(isStyleOnlyEdit("Rename title to Commute")).toBe(true);
    expect(isStyleOnlyEdit("Switch gradient to cobalt")).toBe(true);

    // Must route to primary model
    expect(isStyleOnlyEdit("Redesign widget to track tozai line delay")).toBe(false);
    expect(isStyleOnlyEdit("Remove minor major drop-down")).toBe(false);
    expect(isStyleOnlyEdit("Add an undo button")).toBe(false);
    expect(isStyleOnlyEdit("Change color to slate and add a sparkline")).toBe(false);
    expect(isStyleOnlyEdit("Turn into a habit checklist")).toBe(false);
  });

  it("selectHostedModel routes builds, repairs, and complex edits to primary", () => {
    const cfg = resolveAIConfig({} as Env);
    expect(selectHostedModel(cfg, "build", "Change theme to obsidian").model).toBe(cfg.primary);
    expect(selectHostedModel(cfg, "repair", "Change theme to obsidian").model).toBe(cfg.primary);
    expect(selectHostedModel(cfg, "edit", "Redesign widget to track tozai line delay").model).toBe(cfg.primary);
    expect(selectHostedModel(cfg, "edit", "Make accent amber").model).toBe(cfg.fastEdit);
  });
});

describe("BYOK provider relay security & formatting", () => {
  const providers = [
    { provider: "openai" as const, model: "gpt-5.4", expectedPrefix: "/v1/chat/completions" },
    { provider: "anthropic" as const, model: "claude-sonnet-4-6", expectedPrefix: "/v1/messages" },
    { provider: "gemini" as const, model: "gemini-3.8-flash", expectedPrefix: "/v1beta/models/" },
    { provider: "custom" as const, model: "openai/gpt-5.4-mini", expectedPrefix: "/v1/chat/completions" },
  ];

  for (const p of providers) {
    it(`${p.provider}: never contains host URL or auth headers, uses allowlisted path`, () => {
      const req = buildProviderRelayRequest({
        provider: p.provider,
        model: p.model,
        systemPrompt: "sys",
        userPrompt: "usr",
        useSchema: true,
      });
      expect(req.provider).toBe(p.provider);
      expect(req.path.startsWith(p.expectedPrefix)).toBe(true);
      expect(req.path).not.toContain("://");
      expect((req as Record<string, unknown>).url).toBeUndefined();
      expect((req as Record<string, unknown>).host).toBeUndefined();

      const headerKeys = Object.keys(req.headers).map((k) => k.toLowerCase());
      expect(headerKeys).not.toContain("authorization");
      expect(headerKeys).not.toContain("x-api-key");
      expect(headerKeys).not.toContain("x-goog-api-key");
    });
  }

  it("extractProviderOutput handles all 4 provider shapes (incl. Anthropic tool_use and Gemini thought parts)", () => {
    expect(
      extractProviderOutput("openai", { choices: [{ message: { content: '{"a":1}' } }] })
    ).toBe('{"a":1}');

    expect(
      extractProviderOutput("anthropic", {
        content: [
          { type: "text", text: "ignored" },
          { type: "tool_use", id: "t1", name: "emit_widget", input: { format: 2 } },
        ],
      })
    ).toBe('{"format":2}');

    expect(
      extractProviderOutput("gemini", {
        candidates: [
          {
            content: {
              parts: [
                { text: "internal reasoning", thought: true },
                { text: '{"ok":true}' },
              ],
            },
          },
        ],
      })
    ).toBe('{"ok":true}');

    expect(
      extractProviderOutput("custom", JSON.stringify({ choices: [{ message: { content: '{"c":3}' } }] }))
    ).toBe('{"c":3}');
  });

  it("buildPublicAIConfig filters platform-specific manifests", () => {
    const iosCfg = buildPublicAIConfig({} as Env, "ios");
    const androidCfg = buildPublicAIConfig({} as Env, "android");
    expect(iosCfg.format).toBe(2);
    expect(iosCfg.sources.some((s) => s.kind === "reminders")).toBe(true);
    expect(androidCfg.sources.some((s) => s.kind === "reminders")).toBe(false);
    expect(androidCfg.sources.some((s) => s.kind === "calendar")).toBe(true);
    expect(Object.keys(iosCfg.icons).length).toBeGreaterThanOrEqual(200);
    expect(Object.keys(iosCfg.fonts).length).toBe(11);
  });

  it("resolveAIConfig defaults to Claude Sonnet 4.6 primary, Haiku 4.5 fastEdit, OpenAI fallbacks", () => {
    const cfg = resolveAIConfig({} as Env);
    expect(cfg.primary).toBe("anthropic/claude-sonnet-4-6");
    expect(cfg.fastEdit).toBe("anthropic/claude-haiku-4-5");
    expect(cfg.fallback).toBe("openai/gpt-5.4");
    expect(cfg.safetyFallback).toBe("openai/gpt-5.4-mini");
  });

  it("runHostedV2Model calls anthropic/ without 65KB tool schema (MCP-style raw JSON + cached system)", async () => {
    const calls: Array<{ model: string; input: Record<string, unknown> }> = [];
    const mockEnv = {
      AI: {
        async run(model: string, input: Record<string, unknown>) {
          calls.push({ model, input });
          return {
            content: [{ type: "text", text: '{"format":2,"ok":true}' }],
          };
        },
      },
    } as unknown as Env;

    const res = await runHostedV2Model(
      mockEnv,
      "anthropic/claude-sonnet-4-6",
      "aff-1",
      "sys prompt",
      "user prompt"
    );
    expect(res.model).toBe("anthropic/claude-sonnet-4-6");
    expect(res.content).toBe('{"format":2,"ok":true}');
    expect(calls.length).toBe(1);
    expect(calls[0].model).toBe("anthropic/claude-sonnet-4-6");
    expect(calls[0].input.temperature).toBe(0.2);
    expect(calls[0].input.system).toEqual([
      {
        type: "text",
        text: "sys prompt",
        cache_control: { type: "ephemeral" },
      },
    ]);
    expect(calls[0].input.messages).toEqual([{ role: "user", content: "user prompt" }]);
    expect(calls[0].input.tools).toBeUndefined();
    expect(calls[0].input.tool_choice).toBeUndefined();

    const relay = buildProviderRelayRequest({
      provider: "anthropic",
      model: "claude-sonnet-4-6",
      systemPrompt: "sys",
      userPrompt: "usr",
      useSchema: true,
    });
    expect(relay.body.tools).toBeUndefined();
    expect(relay.body.tool_choice).toBeUndefined();
    expect(relay.body.system).toEqual([
      { type: "text", text: "sys", cache_control: { type: "ephemeral" } },
    ]);
  });

  it("runHostedV2Model options-object overload forwards custom jsonSchema and falls back to openai/gpt-5.4", async () => {
    const calls: Array<{ model: string; input: Record<string, unknown> }> = [];
    const customSchema = {
      type: "object",
      additionalProperties: false,
      required: ["ok"],
      properties: { ok: { type: "boolean" } },
    };
    const mockEnv = {
      AI: {
        async run(model: string, input: Record<string, unknown>) {
          calls.push({ model, input });
          if (model.startsWith("anthropic/")) {
            throw new Error("anthropic_unavailable");
          }
          return { choices: [{ message: { content: '{"ok":true}' } }] };
        },
      },
    } as unknown as Env;

    const res = await runHostedV2Model(mockEnv, {
      model: "anthropic/claude-sonnet-4-6",
      affinityKey: "aff-2",
      systemPrompt: "sys",
      userPrompt: "usr",
      jsonSchema: customSchema,
    });
    expect(res.model).toBe("openai/gpt-5.4");
    expect(res.content).toBe('{"ok":true}');
    const openaiCall = calls.find((c) => c.model === "openai/gpt-5.4");
    expect(openaiCall).toBeDefined();
    expect(
      (openaiCall!.input.response_format as { json_schema?: { schema?: unknown } })?.json_schema?.schema
    ).toEqual(customSchema);
  });

  it("BYOK OpenAI, Gemini, and hosted OpenAI widget builds omit big JSON schema (MCP-style JSON mode)", async () => {
    const oaiRelay = buildProviderRelayRequest({
      provider: "openai",
      model: "gpt-5.4",
      systemPrompt: "sys",
      userPrompt: "usr",
      useSchema: true,
    });
    expect(oaiRelay.body.response_format).toEqual({ type: "json_object" });

    const oaiRetry = buildProviderRelayRequest({
      provider: "openai",
      model: "gpt-5.4",
      systemPrompt: "sys",
      userPrompt: "usr",
      useSchema: false,
    });
    expect(oaiRetry.body.response_format).toBeUndefined();

    const gemRelay = buildProviderRelayRequest({
      provider: "gemini",
      model: "gemini-3.8-flash",
      systemPrompt: "sys",
      userPrompt: "usr",
      useSchema: true,
    });
    const gemGen = gemRelay.body.generationConfig as Record<string, unknown>;
    expect(gemGen.responseMimeType).toBe("application/json");
    expect(gemGen.responseJsonSchema).toBeUndefined();

    const gemRetry = buildProviderRelayRequest({
      provider: "gemini",
      model: "gemini-3.8-flash",
      systemPrompt: "sys",
      userPrompt: "usr",
      useSchema: false,
    });
    const gemRetryGen = gemRetry.body.generationConfig as Record<string, unknown>;
    expect(gemRetryGen.responseMimeType).toBeUndefined();
    expect(gemRetryGen.responseJsonSchema).toBeUndefined();

    const calls: Array<{ model: string; input: Record<string, unknown> }> = [];
    const mockEnv = {
      AI: {
        async run(model: string, input: Record<string, unknown>) {
          calls.push({ model, input });
          return { choices: [{ message: { content: '{"format":2}' } }] };
        },
      },
    } as unknown as Env;
    const res = await runHostedV2Model(mockEnv, "openai/gpt-5.4", "aff-3", "sys", "usr");
    expect(res.model).toBe("openai/gpt-5.4");
    expect(calls[0].input.response_format).toEqual({ type: "json_object" });
  });

  it("buildPublicAIConfig exposes remote config flags, packs, links, banner, and enforces HOSTED_AI_ENABLED=false", () => {
    const def = buildPublicAIConfig({} as Env, "ios");
    expect(def.features).toEqual({
      hostedAIEnabled: true,
      hostedAISalesEnabled: true,
      showPausedBanner: false,
      byokEnabled: true,
      mcpEnabled: true,
      customSourcesEnabled: true,
      sourceInferAIEnabled: true,
      defaultEngine: "hosted",
    });
    expect(def.packs.length).toBe(3);
    expect(def.banner).toBeNull();
    expect(def.links.chatgptPluginUrl).toContain("connect/chatgpt");
    expect(def.links.claudePluginUrl).toContain("connect/claude");
    expect(def.links.geminiPluginUrl).toContain("connect/gemini");
    expect(def.links.supportUrl).toBe("https://aiwidgetmaker.app/support");

    const disabledEnv = {
      HOSTED_AI_ENABLED: "false",
      SHOW_PAUSED_BANNER: "true",
      REMOTE_BANNER_JSON: JSON.stringify({
        id: "pause-2026-12",
        title: "Widget AI paused",
        message: "Use your own API key or MCP.",
        tone: "warning",
        ctaLabel: "Connect Key",
        ctaAction: "byok",
      }),
      MIN_APP_VERSION: "2.0",
    } as unknown as Env;
    const paused = buildPublicAIConfig(disabledEnv, "ios");
    expect(paused.features.hostedAIEnabled).toBe(false);
    expect(paused.features.hostedAISalesEnabled).toBe(false);
    expect(paused.features.showPausedBanner).toBe(true);
    expect(paused.features.defaultEngine).toBe("byok");
    expect(paused.status.minAppVersion).toBe("2.0");
    expect(paused.banner?.id).toBe("pause-2026-12");
    expect(paused.banner?.tone).toBe("warning");
    expect(paused.banner?.ctaAction).toBe("byok");
  });
});
