import { describe, expect, it } from "bun:test";
import { buildPublicAIConfig } from "../../src/engine/config";
import { buildProviderRelayRequest, extractProviderOutput } from "../../src/engine/providers";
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
});
