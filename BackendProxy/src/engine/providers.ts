import { z } from "zod";
import { resolveAIConfig, type Env } from "../types";
import { modelJsonSchema } from "./export/jsonSchema";
import { ModelEnvelopeSchema } from "./schema";

export type ProviderID = "openai" | "anthropic" | "gemini" | "custom";

/**
 * Key-safe relay instruction returned to the client in BYOK mode.
 * INVARIANT: Never contains a host/URL or any Authorization/API-key header.
 * The client builds the URL from its hard-coded provider base and injects the key from Keychain.
 */
export type ProviderRelayRequest = {
  provider: ProviderID;
  path: string;
  headers: Record<string, string>;
  body: Record<string, unknown>;
};

let cachedModelSchema: Record<string, unknown> | null = null;
let cachedAnthropicSchema: Record<string, unknown> | null = null;

function getModelSchema(): Record<string, unknown> {
  if (!cachedModelSchema) cachedModelSchema = modelJsonSchema();
  return cachedModelSchema;
}

export function getAnthropicInputSchema(): Record<string, unknown> {
  if (!cachedAnthropicSchema) {
    cachedAnthropicSchema = z.toJSONSchema(ModelEnvelopeSchema, {
      target: "draft-2020-12",
    }) as Record<string, unknown>;
  }
  return cachedAnthropicSchema;
}

function isOpenAIReasoningModel(model: string): boolean {
  const lower = model.toLowerCase();
  return (
    lower.includes("gpt-5") ||
    lower.includes("gpt-6") ||
    lower.includes("/o1") ||
    lower.includes("/o3") ||
    lower.includes("/o4") ||
    /^o[134](-|$)/.test(lower)
  );
}

function cleanGeminiModelId(model: string): string {
  return model
    .trim()
    .replace(/^google-ai-studio\//i, "")
    .replace(/^google\//i, "")
    .replace(/^models\//i, "");
}

export function buildProviderRelayRequest(opts: {
  provider: ProviderID;
  model: string;
  systemPrompt: string;
  userPrompt: string;
  useSchema: boolean;
}): ProviderRelayRequest {
  const { provider, model, systemPrompt, userPrompt, useSchema } = opts;

  if (provider === "openai") {
    const cleanModel = model.replace(/^openai\//i, "");
    const reasoning = isOpenAIReasoningModel(cleanModel);
    return {
      provider: "openai",
      path: "/v1/chat/completions",
      headers: { "content-type": "application/json" },
      body: {
        model: cleanModel,
        messages: [
          { role: "system", content: systemPrompt },
          { role: "user", content: userPrompt },
        ],
        ...(reasoning
          ? { max_completion_tokens: 4096 }
          : { max_tokens: 4096, temperature: 0.2 }),
        response_format: useSchema
          ? {
              type: "json_schema",
              json_schema: {
                name: "widget_v2_envelope",
                strict: true,
                schema: getModelSchema(),
              },
            }
          : { type: "json_object" },
      },
    };
  }

  if (provider === "anthropic") {
    const cleanModel = model.replace(/^anthropic\//i, "");
    const body: Record<string, unknown> = {
      model: cleanModel,
      max_tokens: 4096,
      system: [
        {
          type: "text",
          text: systemPrompt,
          cache_control: { type: "ephemeral" },
        },
      ],
      messages: [{ role: "user", content: userPrompt }],
    };
    if (useSchema) {
      body.tools = [
        {
          name: "emit_widget",
          description: "Emit Widget Engine v2 envelope JSON.",
          input_schema: getAnthropicInputSchema(),
          cache_control: { type: "ephemeral" },
        },
      ];
      body.tool_choice = { type: "tool", name: "emit_widget" };
    }
    return {
      provider: "anthropic",
      path: "/v1/messages",
      headers: { "content-type": "application/json" },
      body,
    };
  }

  if (provider === "gemini") {
    const cleanModel = cleanGeminiModelId(model);
    const generationConfig: Record<string, unknown> = {
      maxOutputTokens: 4096,
      temperature: 0.2,
      responseMimeType: "application/json",
    };
    if (useSchema) {
      generationConfig.responseJsonSchema = getModelSchema();
    }
    return {
      provider: "gemini",
      path: `/v1beta/models/${encodeURIComponent(cleanModel)}:generateContent`,
      headers: { "content-type": "application/json" },
      body: {
        systemInstruction: { parts: [{ text: systemPrompt }] },
        contents: [{ role: "user", parts: [{ text: userPrompt }] }],
        generationConfig,
      },
    };
  }

  // Custom (OpenRouter / Ollama / OpenAI-compatible)
  return {
    provider: "custom",
    path: "/v1/chat/completions",
    headers: { "content-type": "application/json" },
    body: {
      model,
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: userPrompt },
      ],
      max_tokens: 4096,
      temperature: 0.2,
      response_format: { type: "json_object" },
    },
  };
}

export function extractProviderOutput(provider: ProviderID, providerBody: unknown): string {
  if (typeof providerBody === "string") {
    const trimmed = providerBody.trim();
    if (!trimmed) return "";
    try {
      const parsed = JSON.parse(trimmed);
      if (parsed && typeof parsed === "object") {
        const extracted = extractProviderOutput(provider, parsed);
        if (extracted) return extracted;
      }
    } catch {
      return trimmed;
    }
    return trimmed;
  }

  if (!providerBody || typeof providerBody !== "object") return "";
  const obj = providerBody as Record<string, unknown>;

  if (provider === "anthropic") {
    if (Array.isArray(obj.content)) {
      const toolUse = obj.content.find(
        (b): b is { type: string; input?: unknown } =>
          Boolean(b && typeof b === "object" && (b as Record<string, unknown>).type === "tool_use")
      );
      if (toolUse && toolUse.input !== undefined) {
        return typeof toolUse.input === "string"
          ? toolUse.input
          : JSON.stringify(toolUse.input);
      }
      const texts = obj.content
        .filter(
          (b): b is { type: string; text: string } =>
            Boolean(
              b &&
                typeof b === "object" &&
                (b as Record<string, unknown>).type === "text" &&
                typeof (b as Record<string, unknown>).text === "string"
            )
        )
        .map((b) => b.text)
        .join("");
      if (texts.trim()) return texts.trim();
    }
  }

  // OpenAI / Custom chat completions shape
  if (Array.isArray(obj.choices) && obj.choices.length > 0) {
    const first = obj.choices[0] as Record<string, unknown>;
    const msg = first?.message as Record<string, unknown> | undefined;
    if (typeof msg?.content === "string") return msg.content.trim();
  }

  // Google Gemini generateContent shape (skip thought: true parts)
  if (Array.isArray(obj.candidates) && obj.candidates.length > 0) {
    const first = obj.candidates[0] as Record<string, unknown>;
    const content = first?.content as Record<string, unknown> | undefined;
    if (Array.isArray(content?.parts)) {
      const joined = content.parts
        .filter((p): p is { text: string; thought?: boolean } => {
          if (!p || typeof p !== "object") return false;
          const part = p as Record<string, unknown>;
          return typeof part.text === "string" && !part.thought;
        })
        .map((p) => p.text)
        .join("");
      if (joined.trim()) return joined.trim();
    }
  }

  // Workers AI shape
  if (typeof obj.response === "string") return obj.response.trim();
  if (obj.response !== undefined && obj.response !== null) {
    return JSON.stringify(obj.response);
  }

  return "";
}

async function callSingleHostedV2(
  env: Env,
  model: string,
  gatewayId: string,
  affinityKey: string,
  systemPrompt: string,
  userPrompt: string,
  customSchema?: Record<string, unknown>
): Promise<string> {
  const schema = customSchema ?? getModelSchema();
  const opts = {
    gateway: { id: gatewayId },
    extraHeaders: { "x-session-affinity": affinityKey },
  };
  let res: unknown;

  if (model.startsWith("anthropic/")) {
    const toolPayload: Record<string, unknown> = {
      max_tokens: 4096,
      system: [
        {
          type: "text",
          text: systemPrompt,
          cache_control: { type: "ephemeral" },
        },
      ],
      messages: [{ role: "user", content: userPrompt }],
      tools: [
        {
          name: "emit_widget",
          description: "Emit the requested structured JSON payload.",
          input_schema: customSchema ?? getAnthropicInputSchema(),
          cache_control: { type: "ephemeral" },
        },
      ],
      tool_choice: { type: "tool", name: "emit_widget" },
    };
    const plainPayload: Record<string, unknown> = {
      max_tokens: 4096,
      system: systemPrompt,
      messages: [{ role: "user", content: userPrompt }],
    };

    let lastErr: unknown;
    for (const payload of [toolPayload, plainPayload]) {
      try {
        res = await env.AI.run(model, payload, { gateway: { id: gatewayId } });
        lastErr = undefined;
        break;
      } catch (err) {
        lastErr = err;
      }
    }
    if (lastErr !== undefined) throw lastErr;
    return extractProviderOutput("anthropic", res);
  }

  if (model.startsWith("google/")) {
    const isGemini3 = model.includes("gemini-3");
    const thinkingConfig = isGemini3 ? { thinkingLevel: "minimal" } : { thinkingBudget: 0 };
    const baseGenConfig: Record<string, unknown> = {
      maxOutputTokens: 4096,
      temperature: 0.2,
      responseMimeType: "application/json",
    };
    const baseContents = {
      systemInstruction: { parts: [{ text: systemPrompt }] },
      contents: [{ role: "user", parts: [{ text: userPrompt }] }],
    };

    const attempts: Array<Record<string, unknown>> = [
      { ...baseGenConfig, thinkingConfig, responseJsonSchema: schema },
      { ...baseGenConfig, responseJsonSchema: schema },
      { ...baseGenConfig, thinkingConfig },
      baseGenConfig,
    ];

    let lastErr: unknown;
    for (const generationConfig of attempts) {
      try {
        res = await env.AI.run(model, { ...baseContents, generationConfig }, { gateway: { id: gatewayId } });
        lastErr = undefined;
        break;
      } catch (err) {
        lastErr = err;
      }
    }
    if (lastErr !== undefined) throw lastErr;
    return extractProviderOutput("gemini", res);
  }

  if (model.startsWith("openai/")) {
    const reasoning = isOpenAIReasoningModel(model);
    const basePayload: Record<string, unknown> = {
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: userPrompt },
      ],
      ...(reasoning
        ? { max_completion_tokens: 4096 }
        : { max_tokens: 4096, temperature: 0.2 }),
    };

    const formats: Array<Record<string, unknown>> = [
      {
        type: "json_schema",
        json_schema: {
          name: customSchema ? "structured_response" : "widget_v2_envelope",
          strict: true,
          schema,
        },
      },
      { type: "json_object" },
    ];

    let lastErr: unknown;
    for (const response_format of formats) {
      try {
        res = await env.AI.run(model, { ...basePayload, response_format }, { gateway: { id: gatewayId } });
        lastErr = undefined;
        break;
      } catch (err) {
        lastErr = err;
      }
    }
    if (lastErr !== undefined) throw lastErr;
    return extractProviderOutput("openai", res);
  }

  // Fallback for other Workers AI models
  res = await env.AI.run(
    model,
    {
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: userPrompt },
      ],
      max_tokens: 4096,
      temperature: 0.2,
      response_format: { type: "json_object" },
    },
    opts
  );
  return extractProviderOutput("custom", res);
}

export type RunHostedV2ModelOptions = {
  model: string;
  affinityKey: string;
  systemPrompt: string;
  userPrompt: string;
  jsonSchema?: Record<string, unknown>;
};

export async function runHostedV2Model(
  env: Env,
  options: RunHostedV2ModelOptions
): Promise<{ content: string; model: string }>;
export async function runHostedV2Model(
  env: Env,
  primaryModel: string,
  affinityKey: string,
  systemPrompt: string,
  userPrompt: string,
  customSchema?: Record<string, unknown>
): Promise<{ content: string; model: string }>;
export async function runHostedV2Model(
  env: Env,
  primaryModelOrOptions: string | RunHostedV2ModelOptions,
  affinityKeyArg?: string,
  systemPromptArg?: string,
  userPromptArg?: string,
  customSchemaArg?: Record<string, unknown>
): Promise<{ content: string; model: string }> {
  const isOpts = typeof primaryModelOrOptions === "object" && primaryModelOrOptions !== null;
  const primaryModel = isOpts ? primaryModelOrOptions.model : primaryModelOrOptions;
  const affinityKey = isOpts ? primaryModelOrOptions.affinityKey : (affinityKeyArg ?? "");
  const systemPrompt = isOpts ? primaryModelOrOptions.systemPrompt : (systemPromptArg ?? "");
  const userPrompt = isOpts ? primaryModelOrOptions.userPrompt : (userPromptArg ?? "");
  const customSchema = isOpts ? primaryModelOrOptions.jsonSchema : customSchemaArg;

  const cfg = resolveAIConfig(env);
  const candidates = Array.from(
    new Set([primaryModel, cfg.fallback, cfg.safetyFallback].filter(Boolean))
  );
  let lastErr: unknown;
  for (const model of candidates) {
    try {
      const content = await callSingleHostedV2(
        env,
        model,
        cfg.gatewayId,
        affinityKey,
        systemPrompt,
        userPrompt,
        customSchema
      );
      if (content) return { content, model };
      lastErr = new Error("empty_model_response");
    } catch (err) {
      lastErr = err;
    }
  }
  throw lastErr ?? new Error("all_models_failed");
}
