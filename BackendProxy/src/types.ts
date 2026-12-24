export type ExecutionContext = {
  waitUntil(promise: Promise<unknown>): void;
};

export type D1PreparedStatement = {
  bind(...values: unknown[]): D1PreparedStatement;
  first<T = Record<string, unknown>>(): Promise<T | null>;
  all<T = Record<string, unknown>>(): Promise<{ results?: T[] }>;
  run(): Promise<{ meta?: { changes?: number } }>;
};

export type D1Database = {
  prepare(sql: string): D1PreparedStatement;
};

export type WorkersAI = {
  run(
    model: string,
    input: Record<string, unknown>,
    options?: { gateway?: { id: string }; extraHeaders?: Record<string, string> }
  ): Promise<unknown>;
};

export type Env = {
  DB: D1Database;
  AI: WorkersAI;
  SESSION_SECRET?: string;
  AI_GATEWAY_ID?: string;
  AI_PRIMARY_MODEL?: string;
  AI_FAST_EDIT_MODEL?: string;
  AI_FALLBACK_MODEL?: string;
  AI_SAFETY_FALLBACK_MODEL?: string;
  OPENAI_APPS_CHALLENGE?: string;
  CLAUDE_PLUGIN_URL?: string;
  CHATGPT_PLUGIN_URL?: string;
  GEMINI_PLUGIN_URL?: string;
  MCP_DEFAULT_FORMAT?: string;
};

export const SCHEMA_VERSION = "v6";
export const STARTER_CREDITS = 9;
export const COST = { build: 3, edit: 1, refresh: 1 } as const;
export const BUNDLE_ID = "app.aiwidgetmaker";
export const APPLE_ISS = "https://appleid.apple.com";
export const SESSION_TTL_SEC = 30 * 86400;
export const PACK_CREDITS: Record<string, number> = {
  "app.aiwidgetmaker.credits.300": 60,
  "app.aiwidgetmaker.credits.1200": 240,
  "app.aiwidgetmaker.credits.4000": 800,
};

export const DEFAULT_AI_GATEWAY_ID = "default";
export const DEFAULT_PRIMARY_MODEL = "anthropic/claude-sonnet-4-6";
export const DEFAULT_FAST_EDIT_MODEL = "anthropic/claude-haiku-4-5";
export const DEFAULT_FALLBACK_MODEL = "openai/gpt-5.4";
export const DEFAULT_SAFETY_FALLBACK_MODEL = "openai/gpt-5.4-mini";

export const MAX_USER_CALLS_PER_HOUR = 15;
export const MAX_REPAIRS_PER_HOUR = 3;
export const MAX_REPAIRS_PER_DAY = 6;
export const MAX_GLOBAL_CALLS_PER_DAY = 400;

export type ResolvedAIConfig = {
  gatewayId: string;
  primary: string;
  fastEdit: string;
  fallback: string;
  safetyFallback: string;
};

function envStr(val: string | undefined, fallback: string): string {
  const t = typeof val === "string" ? val.trim() : "";
  return t.length > 0 ? t : fallback;
}

export function resolveMcpDefaultFormat(env: Env): 1 | 2 {
  return String(env.MCP_DEFAULT_FORMAT ?? "").trim() === "2" ? 2 : 1;
}

export function resolveAIConfig(env: Env): ResolvedAIConfig {
  return {
    gatewayId: envStr(env.AI_GATEWAY_ID, DEFAULT_AI_GATEWAY_ID),
    primary: envStr(env.AI_PRIMARY_MODEL, DEFAULT_PRIMARY_MODEL),
    fastEdit: envStr(env.AI_FAST_EDIT_MODEL, DEFAULT_FAST_EDIT_MODEL),
    fallback: envStr(env.AI_FALLBACK_MODEL, DEFAULT_FALLBACK_MODEL),
    safetyFallback: envStr(env.AI_SAFETY_FALLBACK_MODEL, DEFAULT_SAFETY_FALLBACK_MODEL),
  };
}
