import { resolveAIConfig, type Env } from "./types";

export function extractModelText(res: unknown): string {
  if (!res || typeof res !== "object") return "";
  const obj = res as Record<string, unknown>;

  // Anthropic Messages shape: content[] with tool_use or text blocks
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

  // OpenAI chat completions shape: choices[0].message.content
  if (Array.isArray(obj.choices) && obj.choices.length > 0) {
    const first = obj.choices[0] as Record<string, unknown>;
    const msg = first?.message as Record<string, unknown> | undefined;
    if (typeof msg?.content === "string") return msg.content;
  }

  // Google Gemini generateContent shape: candidates[0].content.parts
  if (Array.isArray(obj.candidates) && obj.candidates.length > 0) {
    const first = obj.candidates[0] as Record<string, unknown>;
    const content = first?.content as Record<string, unknown> | undefined;
    if (Array.isArray(content?.parts)) {
      return content.parts
        .filter((p): p is { text: string; thought?: boolean } => {
          if (!p || typeof p !== "object") return false;
          const part = p as Record<string, unknown>;
          return typeof part.text === "string" && !part.thought;
        })
        .map((p) => p.text)
        .join("");
    }
  }

  // Cloudflare Workers AI shape: response
  if (typeof obj.response === "string") return obj.response;
  if (obj.response !== undefined && obj.response !== null) {
    return JSON.stringify(obj.response);
  }
  return "";
}

export async function callSingleModel(
  env: Env,
  model: string,
  gatewayId: string,
  affinityKey: string,
  systemPrompt: string,
  userPrompt: string,
  useJsonFormat: boolean
): Promise<string> {
  let res: unknown;

  if (model.startsWith("google/")) {
    const isGemini3 = model.includes("gemini-3");
    const maxTokens = isGemini3 ? 4096 : model.includes("flash-lite") ? 1500 : 3000;
    const plainGenConfig: Record<string, unknown> = {
      maxOutputTokens: maxTokens,
      temperature: 0.2,
    };
    const thinkingConfig = isGemini3
      ? { thinkingLevel: "minimal" }
      : { thinkingBudget: 0 };
    const jsonExtra = useJsonFormat ? { responseMimeType: "application/json" } : {};
    const baseContents = {
      systemInstruction: { parts: [{ text: systemPrompt }] },
      contents: [{ role: "user", parts: [{ text: userPrompt }] }],
    };
    const opts = { gateway: { id: gatewayId } };

    const attempts: Array<Record<string, unknown>> = [
      { ...plainGenConfig, thinkingConfig, ...jsonExtra },
      ...(useJsonFormat ? [{ ...plainGenConfig, ...jsonExtra }] : []),
      plainGenConfig,
    ];

    let lastGoogleErr: unknown;
    for (const genConfig of attempts) {
      try {
        res = await env.AI.run(model, { ...baseContents, generationConfig: genConfig }, opts);
        lastGoogleErr = undefined;
        break;
      } catch (err) {
        lastGoogleErr = err;
      }
    }
    if (lastGoogleErr !== undefined) throw lastGoogleErr;
  } else if (model.startsWith("anthropic/")) {
    res = await env.AI.run(
      model,
      {
        max_tokens: 3500,
        system: systemPrompt,
        messages: [{ role: "user", content: userPrompt }],
      },
      { gateway: { id: gatewayId } }
    );
  } else if (model.startsWith("openai/")) {
    const lower = model.toLowerCase();
    const isReasoning =
      lower.includes("gpt-5") ||
      lower.includes("gpt-6") ||
      lower.includes("/o1") ||
      lower.includes("/o3") ||
      lower.includes("/o4");
    const basePayload: Record<string, unknown> = {
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: userPrompt },
      ],
      ...(isReasoning
        ? { max_completion_tokens: 3500 }
        : { max_tokens: 3000, temperature: 0.2 }),
    };
    const opts = { gateway: { id: gatewayId } };

    if (useJsonFormat) {
      try {
        res = await env.AI.run(
          model,
          { ...basePayload, response_format: { type: "json_object" } },
          opts
        );
      } catch {
        res = await env.AI.run(model, basePayload, opts);
      }
    } else {
      res = await env.AI.run(model, basePayload, opts);
    }
  } else {
    // @cf/... Workers AI safety fallback
    const basePayload: Record<string, unknown> = {
      messages: [
        { role: "system", content: systemPrompt },
        { role: "user", content: userPrompt },
      ],
      max_tokens: 2048,
      temperature: 0.2,
    };
    const opts = {
      gateway: { id: gatewayId },
      extraHeaders: { "x-session-affinity": affinityKey },
    };

    if (useJsonFormat) {
      try {
        res = await env.AI.run(
          model,
          { ...basePayload, response_format: { type: "json_object" } },
          opts
        );
      } catch {
        res = await env.AI.run(model, basePayload, opts);
      }
    } else {
      res = await env.AI.run(model, basePayload, opts);
    }
  }

  const text = extractModelText(res).trim();
  if (!text) {
    throw new Error("empty_model_response");
  }
  return text;
}

export async function runAIModel(
  env: Env,
  primaryModel: string,
  affinityKey: string,
  systemPrompt: string,
  userPrompt: string,
  useJsonFormat: boolean
): Promise<{ content: string; model: string }> {
  const cfg = resolveAIConfig(env);
  const candidates = Array.from(
    new Set([primaryModel, cfg.fallback, cfg.safetyFallback].filter(Boolean))
  );
  let lastErr: unknown;
  for (const model of candidates) {
    try {
      const content = await callSingleModel(
        env,
        model,
        cfg.gatewayId,
        affinityKey,
        systemPrompt,
        userPrompt,
        useJsonFormat
      );
      return { content, model };
    } catch (err) {
      lastErr = err;
    }
  }
  throw lastErr ?? new Error("all_models_failed");
}
