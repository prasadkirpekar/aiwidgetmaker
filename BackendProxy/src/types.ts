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
  SUPPORT_URL?: string;
  MCP_DEFAULT_FORMAT?: string;
  HOSTED_AI_ENABLED?: string;
  HOSTED_AI_SALES_ENABLED?: string;
  SHOW_PAUSED_BANNER?: string;
  BYOK_ENABLED?: string;
  MCP_ENABLED?: string;
  CUSTOM_SOURCES_ENABLED?: string;
  SOURCE_INFER_AI_ENABLED?: string;
  DEFAULT_ENGINE?: string;
  REMOTE_BANNER_JSON?: string;
  MIN_APP_VERSION?: string;
  RECOMMENDED_APP_VERSION?: string;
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

function envStrOrNull(val: string | undefined): string | null {
  const t = typeof val === "string" ? val.trim() : "";
  return t.length > 0 ? t : null;
}

function envBool(val: string | undefined, defaultVal: boolean): boolean {
  if (typeof val !== "string") return defaultVal;
  const norm = val.trim().toLowerCase();
  if (norm === "0" || norm === "false" || norm === "off" || norm === "no") return false;
  if (norm === "1" || norm === "true" || norm === "on" || norm === "yes") return true;
  return defaultVal;
}

export type RemoteBannerConfig = {
  id: string;
  title: string;
  message: string;
  tone: "info" | "warning";
  ctaLabel: string | null;
  ctaAction: "byok" | "mcp" | "update" | "support" | null;
};

export type RemotePackConfig = {
  id: string;
  productId: string;
  credits: number;
  title: string;
  subtitle: string;
  badge: string | null;
};

export type ResolvedRemoteConfig = {
  features: {
    hostedAIEnabled: boolean;
    hostedAISalesEnabled: boolean;
    showPausedBanner: boolean;
    byokEnabled: boolean;
    mcpEnabled: boolean;
    customSourcesEnabled: boolean;
    sourceInferAIEnabled: boolean;
    defaultEngine: "hosted" | "byok" | "mcp";
  };
  banner: RemoteBannerConfig | null;
  status: {
    minAppVersion: string | null;
    recommendedAppVersion: string | null;
  };
  links: {
    chatgptPluginUrl: string;
    claudePluginUrl: string;
    geminiPluginUrl: string;
    supportUrl: string;
  };
  packs: RemotePackConfig[];
};

const VALID_CTA_ACTIONS = new Set(["byok", "mcp", "update", "support"]);

function parseRemoteBanner(raw: string | undefined): RemoteBannerConfig | null {
  const t = envStrOrNull(raw);
  if (!t) return null;
  try {
    const obj = JSON.parse(t) as Record<string, unknown>;
    const id = typeof obj.id === "string" ? obj.id.trim() : "";
    const title = typeof obj.title === "string" ? obj.title.trim() : "";
    const message = typeof obj.message === "string" ? obj.message.trim() : "";
    if (!id || !title || !message) return null;
    const tone = obj.tone === "warning" ? "warning" : "info";
    const ctaLabel = typeof obj.ctaLabel === "string" && obj.ctaLabel.trim() ? obj.ctaLabel.trim() : null;
    const rawAction = typeof obj.ctaAction === "string" ? obj.ctaAction.trim().toLowerCase() : "";
    const ctaAction = VALID_CTA_ACTIONS.has(rawAction)
      ? (rawAction as "byok" | "mcp" | "update" | "support")
      : null;
    return { id, title, message, tone, ctaLabel, ctaAction };
  } catch {
    return null;
  }
}

export function resolveRemoteConfig(env: Env): ResolvedRemoteConfig {
  const hostedAIEnabled = envBool(env.HOSTED_AI_ENABLED, true);
  const hostedAISalesEnabled = hostedAIEnabled && envBool(env.HOSTED_AI_SALES_ENABLED, true);
  const showPausedBanner = envBool(env.SHOW_PAUSED_BANNER, false);
  const byokEnabled = envBool(env.BYOK_ENABLED, true);
  const mcpEnabled = envBool(env.MCP_ENABLED, true);
  const customSourcesEnabled = envBool(env.CUSTOM_SOURCES_ENABLED, true);
  const sourceInferAIEnabled = envBool(env.SOURCE_INFER_AI_ENABLED, true);

  const rawDefault = envStr(env.DEFAULT_ENGINE, "hosted").toLowerCase();
  let defaultEngine: "hosted" | "byok" | "mcp" =
    rawDefault === "byok" || rawDefault === "mcp" ? rawDefault : "hosted";
  if (!hostedAIEnabled && defaultEngine === "hosted") {
    defaultEngine = byokEnabled ? "byok" : "mcp";
  }

  return {
    features: {
      hostedAIEnabled,
      hostedAISalesEnabled,
      showPausedBanner,
      byokEnabled,
      mcpEnabled,
      customSourcesEnabled,
      sourceInferAIEnabled,
      defaultEngine,
    },
    banner: parseRemoteBanner(env.REMOTE_BANNER_JSON),
    status: {
      minAppVersion: envStrOrNull(env.MIN_APP_VERSION),
      recommendedAppVersion: envStrOrNull(env.RECOMMENDED_APP_VERSION),
    },
    links: {
      chatgptPluginUrl: envStr(env.CHATGPT_PLUGIN_URL, "https://api.aiwidgetmaker.app/connect/chatgpt"),
      claudePluginUrl: envStr(env.CLAUDE_PLUGIN_URL, "https://api.aiwidgetmaker.app/connect/claude"),
      geminiPluginUrl: envStr(env.GEMINI_PLUGIN_URL, "https://api.aiwidgetmaker.app/connect/gemini"),
      supportUrl: envStr(env.SUPPORT_URL, "https://aiwidgetmaker.app/support"),
    },
    packs: [
      {
        id: "pack-300",
        productId: "app.aiwidgetmaker.credits.300",
        credits: PACK_CREDITS["app.aiwidgetmaker.credits.300"],
        title: `Starter Pack · ${PACK_CREDITS["app.aiwidgetmaker.credits.300"]} Credits`,
        subtitle: `${Math.floor(PACK_CREDITS["app.aiwidgetmaker.credits.300"] / COST.build)} new builds or ${PACK_CREDITS["app.aiwidgetmaker.credits.300"]} edits`,
        badge: null,
      },
      {
        id: "pack-1200",
        productId: "app.aiwidgetmaker.credits.1200",
        credits: PACK_CREDITS["app.aiwidgetmaker.credits.1200"],
        title: `Creator Pack · ${PACK_CREDITS["app.aiwidgetmaker.credits.1200"]} Credits`,
        subtitle: `${Math.floor(PACK_CREDITS["app.aiwidgetmaker.credits.1200"] / COST.build)} new builds or ${PACK_CREDITS["app.aiwidgetmaker.credits.1200"]} edits`,
        badge: "Best Value",
      },
      {
        id: "pack-4000",
        productId: "app.aiwidgetmaker.credits.4000",
        credits: PACK_CREDITS["app.aiwidgetmaker.credits.4000"],
        title: `Power Pack · ${PACK_CREDITS["app.aiwidgetmaker.credits.4000"]} Credits`,
        subtitle: `${Math.floor(PACK_CREDITS["app.aiwidgetmaker.credits.4000"] / COST.build)} new builds or ${PACK_CREDITS["app.aiwidgetmaker.credits.4000"]} edits`,
        badge: null,
      },
    ],
  };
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
