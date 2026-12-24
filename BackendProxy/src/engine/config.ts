import fontsRegistry from "../../../shared/fonts.json";
import { BUILTIN_SOURCE_MANIFESTS } from "../sources/manifests";
import { COST, STARTER_CREDITS, resolveRemoteConfig, type Env } from "../types";
import { ICONS_REGISTRY } from "./schema";
import type { ProviderID, ProviderRelayRequest } from "./providers";

export type ModelOptionConfig = {
  id: string;
  label: string;
  tier: "recommended" | "balanced" | "lightweight";
  note: string;
};

export type ProviderConfigEntry = {
  id: ProviderID;
  displayName: string;
  defaultModel: string;
  allowedPathPrefixes: string[];
  models: ModelOptionConfig[];
  testKeyRequest: ProviderRelayRequest;
};

const PROVIDERS: ProviderConfigEntry[] = [
  {
    id: "openai",
    displayName: "OpenAI",
    defaultModel: "gpt-5.4",
    allowedPathPrefixes: ["/v1/chat/completions", "/v1/responses"],
    models: [
      { id: "gpt-5.4", label: "GPT-5.4", tier: "recommended", note: "Sharpest layouts & first-try accuracy" },
      { id: "gpt-5.4-mini", label: "GPT-5.4 Mini", tier: "balanced", note: "Fast, great for edits & daily builds" },
      { id: "gpt-4.1-mini", label: "GPT-4.1 Mini", tier: "lightweight", note: "Lowest cost option" },
    ],
    testKeyRequest: {
      provider: "openai",
      path: "/v1/chat/completions",
      headers: { "content-type": "application/json" },
      body: {
        model: "gpt-4.1-mini",
        messages: [{ role: "user", content: "Reply ok" }],
        max_tokens: 16,
      },
    },
  },
  {
    id: "anthropic",
    displayName: "Anthropic",
    defaultModel: "claude-sonnet-4-6",
    allowedPathPrefixes: ["/v1/messages"],
    models: [
      { id: "claude-sonnet-4-6", label: "Claude Sonnet 4.6", tier: "recommended", note: "Best design sense & tool accuracy" },
      { id: "claude-opus-4-6", label: "Claude Opus 4.6", tier: "balanced", note: "Deepest reasoning for complex boards" },
      { id: "claude-haiku-4-5", label: "Claude Haiku 4.5", tier: "lightweight", note: "Fastest Anthropic option" },
    ],
    testKeyRequest: {
      provider: "anthropic",
      path: "/v1/messages",
      headers: { "content-type": "application/json" },
      body: {
        model: "claude-haiku-4-5",
        max_tokens: 16,
        messages: [{ role: "user", content: "Reply ok" }],
      },
    },
  },
  {
    id: "gemini",
    displayName: "Google Gemini",
    defaultModel: "gemini-3.8-flash",
    allowedPathPrefixes: ["/v1beta/models/"],
    models: [
      { id: "gemini-3.8-flash", label: "Gemini 3.8 Flash", tier: "recommended", note: "Fast and strong widget layouts" },
      { id: "gemini-2.5-pro", label: "Gemini 2.5 Pro", tier: "balanced", note: "Thorough multi-band boards" },
      { id: "gemini-2.5-flash-lite", label: "Gemini 2.5 Flash Lite", tier: "lightweight", note: "Ultra-fast lightweight option" },
    ],
    testKeyRequest: {
      provider: "gemini",
      path: "/v1beta/models/gemini-2.5-flash-lite:generateContent",
      headers: { "content-type": "application/json" },
      body: {
        contents: [{ role: "user", parts: [{ text: "Reply ok" }] }],
        generationConfig: { maxOutputTokens: 16 },
      },
    },
  },
  {
    id: "custom",
    displayName: "Custom / OpenRouter / Ollama",
    defaultModel: "openai/gpt-5.4-mini",
    allowedPathPrefixes: ["/v1/chat/completions"],
    models: [],
    testKeyRequest: {
      provider: "custom",
      path: "/v1/chat/completions",
      headers: { "content-type": "application/json" },
      body: {
        messages: [{ role: "user", content: "Reply ok" }],
        max_tokens: 16,
      },
    },
  },
];

export function buildPublicAIConfig(env: Env, platform?: "ios" | "android") {
  const sources = platform
    ? BUILTIN_SOURCE_MANIFESTS.filter((m) => m.platforms.includes(platform))
    : BUILTIN_SOURCE_MANIFESTS;
  const remote = resolveRemoteConfig(env);

  return {
    format: 2,
    schemaVersion: "v2",
    costs: { build: COST.build, edit: COST.edit },
    starterCredits: STARTER_CREDITS,
    features: remote.features,
    packs: remote.packs,
    banner: remote.banner,
    status: remote.status,
    links: remote.links,
    limits: {
      maxStateKeys: 24,
      maxDerivedKeys: 12,
      maxSources: 4,
      maxRepairs: 2,
      byokPerHour: 60,
      compilePerHour: 120,
    },
    phases: {
      designing: "Designing with Widget AI…",
      compiling: "Checking layout & bindings…",
      repairing: "Polishing layout fit…",
    },
    providers: PROVIDERS,
    icons: ICONS_REGISTRY,
    fonts: fontsRegistry,
    sources,
  };
}
