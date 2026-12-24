// Spike: tests structured-output JSON Schema acceptance on OpenAI gpt-5.4 and Gemini.
// NEVER hardcode API keys; pass CLOUDFLARE_API_TOKEN / OPENAI_API_KEY via env vars.
// Run: /opt/homebrew/bin/bun scripts/spike-structured.ts
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { compile } from "../src/engine/compile";
import { geminiJsonSchema, modelJsonSchema } from "../src/engine/export/jsonSchema";

const OUT_PATH =
  "/Users/prasad/.gemini/antigravity/brain/1a7f669f-15d1-4524-9eb4-1261de666a22/scratch/spike_results.json";
const GATEWAY_URL =
  "https://gateway.ai.cloudflare.com/v1/fe498648876eb9d3fbcdc13703401c08/default/compat/chat/completions";
const SYSTEM = "You design iOS widgets. Output JSON matching the schema.";
const USER = "Build a widget to track Tozai line train delays";

type TargetResult = {
  target: string;
  endpoint: string;
  model: string;
  variant: "recursive" | "unrolled";
  httpStatus: number | null;
  schemaAccepted: boolean;
  latencyMs: number;
  compileOk: boolean;
  errorCodes: string[];
  errorDetail: string | null;
};

async function callCompat(
  url: string,
  authHeader: Record<string, string>,
  model: string,
  schema: Record<string, unknown>,
  variant: "recursive" | "unrolled",
  target: string,
  extraBody: Record<string, unknown> = {}
): Promise<TargetResult> {
  const started = Date.now();
  try {
    const resp = await fetch(url, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        ...authHeader,
      },
      body: JSON.stringify({
        model,
        messages: [
          { role: "system", content: SYSTEM },
          { role: "user", content: USER },
        ],
        response_format: {
          type: "json_schema",
          json_schema: {
            name: "widget_v2_envelope",
            strict: true,
            schema,
          },
        },
        ...extraBody,
      }),
    });
    const latencyMs = Date.now() - started;
    const text = await resp.text();
    if (!resp.ok) {
      return {
        target,
        endpoint: url,
        model,
        variant,
        httpStatus: resp.status,
        schemaAccepted: false,
        latencyMs,
        compileOk: false,
        errorCodes: [`http_${resp.status}`],
        errorDetail: text.slice(0, 600),
      };
    }
    let parsed: Record<string, unknown>;
    try {
      parsed = JSON.parse(text) as Record<string, unknown>;
    } catch {
      return {
        target,
        endpoint: url,
        model,
        variant,
        httpStatus: resp.status,
        schemaAccepted: true,
        latencyMs,
        compileOk: false,
        errorCodes: ["gateway_non_json"],
        errorDetail: text.slice(0, 400),
      };
    }
    const content =
      ((parsed.choices as Array<{ message?: { content?: string } }> | undefined)?.[0]?.message
        ?.content) ?? "";
    const compiled = compile(content, { mode: "build", prompt: USER });
    return {
      target,
      endpoint: url,
      model,
      variant,
      httpStatus: resp.status,
      schemaAccepted: true,
      latencyMs,
      compileOk: compiled.ok,
      errorCodes: compiled.ok ? [] : [...new Set(compiled.errors.map((e) => e.code))],
      errorDetail: compiled.ok
        ? null
        : compiled.errors.slice(0, 5).map((e) => `${e.path}: ${e.code} (${e.message})`).join(" | "),
    };
  } catch (err) {
    return {
      target,
      endpoint: url,
      model,
      variant,
      httpStatus: null,
      schemaAccepted: false,
      latencyMs: Date.now() - started,
      compileOk: false,
      errorCodes: ["network_error"],
      errorDetail: String(err).slice(0, 400),
    };
  }
}

async function main() {
  const cfToken = process.env.CLOUDFLARE_API_TOKEN ?? "";
  const openaiKey = process.env.OPENAI_API_KEY ?? "";
  const recursiveSchema = modelJsonSchema();
  const { unrolled: unrolledSchema } = geminiJsonSchema(6);
  const results: TargetResult[] = [];

  // 1. OpenAI gpt-5.4 via Cloudflare AI Gateway compat first, fallback to direct OpenAI API
  let openaiDone = false;
  if (cfToken) {
    const r = await callCompat(
      GATEWAY_URL,
      { "cf-aig-authorization": `Bearer ${cfToken}` },
      "openai/gpt-5.4",
      recursiveSchema,
      "recursive",
      "openai-gateway",
      { max_completion_tokens: 3000 }
    );
    results.push(r);
    if (r.httpStatus !== 401 && r.httpStatus !== 403 && r.httpStatus !== 404) {
      openaiDone = true;
      if (!r.schemaAccepted) {
        const r2 = await callCompat(
          GATEWAY_URL,
          { "cf-aig-authorization": `Bearer ${cfToken}` },
          "openai/gpt-5.4",
          unrolledSchema,
          "unrolled",
          "openai-gateway-unrolled",
          { max_completion_tokens: 3000 }
        );
        results.push(r2);
      }
    }
  }

  if (!openaiDone && openaiKey) {
    const r = await callCompat(
      "https://api.openai.com/v1/chat/completions",
      { Authorization: `Bearer ${openaiKey}` },
      "gpt-5.4",
      recursiveSchema,
      "recursive",
      "openai-direct",
      { max_completion_tokens: 3000 }
    );
    results.push(r);
    if (!r.schemaAccepted) {
      const r2 = await callCompat(
        "https://api.openai.com/v1/chat/completions",
        { Authorization: `Bearer ${openaiKey}` },
        "gpt-5.4",
        unrolledSchema,
        "unrolled",
        "openai-direct-unrolled",
        { max_completion_tokens: 3000 }
      );
      results.push(r2);
    }
  }

  // 2. Gemini via Cloudflare AI Gateway compat
  if (cfToken) {
    const geminiModels = ["google-ai-studio/gemini-3.8-flash", "google/gemini-3.8-flash"];
    for (const gm of geminiModels) {
      const rec = await callCompat(
        GATEWAY_URL,
        { "cf-aig-authorization": `Bearer ${cfToken}` },
        gm,
        recursiveSchema,
        "recursive",
        `gemini-${gm}`
      );
      results.push(rec);
      if (rec.schemaAccepted) break;
      const unr = await callCompat(
        GATEWAY_URL,
        { "cf-aig-authorization": `Bearer ${cfToken}` },
        gm,
        unrolledSchema,
        "unrolled",
        `gemini-${gm}-unrolled`
      );
      results.push(unr);
      if (unr.schemaAccepted) break;
    }
  } else {
    results.push({
      target: "gemini",
      endpoint: GATEWAY_URL,
      model: "google-ai-studio/gemini-3.8-flash",
      variant: "recursive",
      httpStatus: null,
      schemaAccepted: false,
      latencyMs: 0,
      compileOk: false,
      errorCodes: ["untested"],
      errorDetail: "CLOUDFLARE_API_TOKEN not set",
    });
  }

  mkdirSync(dirname(OUT_PATH), { recursive: true });
  writeFileSync(OUT_PATH, JSON.stringify({ generatedAt: new Date().toISOString(), results }, null, 2) + "\n");
  console.log(JSON.stringify(results, null, 2));
}

main();
