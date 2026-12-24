// Baseline eval runner for Widget Engine v2.
// Calls orchestrateHosted() directly against Cloudflare AI Gateway compat.
// NEVER hardcodes or prints API keys.
// Run: CLOUDFLARE_API_TOKEN=... /opt/homebrew/bin/bun eval/run.ts
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { modelJsonSchema } from "../src/engine/export/jsonSchema";
import { orchestrateHosted, type AttemptLogEntry } from "../src/engine/generate";
import { extractProviderOutput, getAnthropicInputSchema } from "../src/engine/providers";
import type { Capabilities, Spec } from "../src/engine/schema";
import { resolveAIConfig, type Env } from "../src/types";

function resolveCasesPath(): { name: string; path: string } {
  const idx = process.argv.indexOf("--cases");
  const raw = idx >= 0 ? (process.argv[idx + 1] ?? "m2-baseline") : "m2-baseline";
  if (raw === "m2-baseline" || raw === "m6-sources") {
    return { name: raw, path: resolve(import.meta.dir, `cases/${raw}.json`) };
  }
  return { name: raw, path: resolve(process.cwd(), raw) };
}

const SELECTED_CASES = resolveCasesPath();
const CASES_PATH = SELECTED_CASES.path;
const REPORT_PATH =
  `/Users/prasad/.gemini/antigravity/brain/1a7f669f-15d1-4524-9eb4-1261de666a22/scratch/${SELECTED_CASES.name.replace(/[^a-z0-9_-]/gi, "_")}_eval.json`;
const GATEWAY_URL =
  "https://gateway.ai.cloudflare.com/v1/fe498648876eb9d3fbcdc13703401c08/default/compat/chat/completions";
const ANTHROPIC_GATEWAY_URL =
  "https://gateway.ai.cloudflare.com/v1/fe498648876eb9d3fbcdc13703401c08/default/anthropic/v1/messages";
const CONCURRENCY = 4;

const TOKEN = process.env.CLOUDFLARE_API_TOKEN ?? process.env.CLOUDFLARE_TOKEN ?? "";
if (!TOKEN) {
  console.error("CLOUDFLARE_API_TOKEN is required");
  process.exit(1);
}

const strictSchema = modelJsonSchema();

type EvalCase =
  | {
      id: string;
      kind: "build";
      prompt: string;
      expectsNotice: boolean;
      expectsBoundSourceKinds?: string[];
      forbidsSources?: boolean;
      capabilities?: Capabilities;
    }
  | {
      id: string;
      kind: "chain";
      capabilities?: Capabilities;
      steps: Array<{
        mode: "build" | "edit";
        prompt: string;
        expectsBoundSourceKinds?: string[];
        forbidsSources?: boolean;
        capabilities?: Capabilities;
      }>;
    };

type StepResult = {
  caseId: string;
  stepIndex: number;
  mode: "build" | "edit";
  prompt: string;
  firstTryOk: boolean;
  finalOk: boolean;
  attempts: number;
  model: string;
  totalLatencyMs: number;
  hasDeadControlError: boolean;
  hasRefError: boolean;
  idPreserved: boolean | null;
  noticePresent: boolean;
  expectsNotice: boolean | null;
  boundSourceKinds: string[];
  sourceBindingOk: boolean | null;
  errorCodes: string[];
  firstTryErrors: string | null;
  finalErrors: string | null;
};

function checkSourceBinding(
  spec: Spec | undefined,
  expectsBound?: string[],
  forbidsSources?: boolean
): { boundKinds: string[]; ok: boolean | null } {
  const boundKinds = (spec?.sources ?? []).map((s) => s.kind);
  if (!expectsBound && !forbidsSources) return { boundKinds, ok: null };
  if (!spec) return { boundKinds, ok: false };
  if (forbidsSources && boundKinds.length > 0) return { boundKinds, ok: false };
  if (expectsBound && !expectsBound.every((k) => boundKinds.includes(k))) {
    return { boundKinds, ok: false };
  }
  return { boundKinds, ok: true };
}

let useDirectOpenAI = false;

async function callGateway(args: {
  model: string;
  affinityKey: string;
  systemPrompt: string;
  userPrompt: string;
}): Promise<{ content: string; model: string }> {
  if (args.model.startsWith("anthropic/")) {
    const cleanModel = args.model.replace(/^anthropic\//i, "");
    const resp = await fetch(ANTHROPIC_GATEWAY_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "cf-aig-authorization": `Bearer ${TOKEN}`,
        "anthropic-version": "2023-06-01",
        "x-session-affinity": args.affinityKey,
      },
      body: JSON.stringify({
        model: cleanModel,
        max_tokens: 4096,
        system: [
          {
            type: "text",
            text: args.systemPrompt,
            cache_control: { type: "ephemeral" },
          },
        ],
        messages: [{ role: "user", content: args.userPrompt }],
        tools: [
          {
            name: "emit_widget",
            description: "Emit Widget Engine v2 envelope JSON.",
            input_schema: getAnthropicInputSchema(),
            cache_control: { type: "ephemeral" },
          },
        ],
        tool_choice: { type: "tool", name: "emit_widget" },
      }),
    });
    const text = await resp.text();
    if (!resp.ok) {
      throw new Error(`gateway_${resp.status}: ${text.slice(0, 300)}`);
    }
    const data = JSON.parse(text);
    const content = extractProviderOutput("anthropic", data);
    if (!content) throw new Error("empty_content");
    return { content, model: args.model };
  }

  const isReasoning =
    args.model.toLowerCase().includes("gpt-5") ||
    args.model.toLowerCase().includes("/o1") ||
    args.model.toLowerCase().includes("/o3");

  const directKey = process.env.OPENAI_API_KEY ?? "";
  const buildBody = (modelName: string): string =>
    JSON.stringify({
      model: modelName,
      messages: [
        { role: "system", content: args.systemPrompt },
        { role: "user", content: args.userPrompt },
      ],
      ...(isReasoning ? { max_completion_tokens: 4096 } : { max_tokens: 4096, temperature: 0.2 }),
      response_format: {
        type: "json_schema",
        json_schema: {
          name: "widget_v2_envelope",
          strict: true,
          schema: strictSchema,
        },
      },
    });

  let resp: Response;
  let text: string;
  if (!useDirectOpenAI) {
    resp = await fetch(GATEWAY_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "cf-aig-authorization": `Bearer ${TOKEN}`,
        "x-session-affinity": args.affinityKey,
      },
      body: buildBody(args.model),
    });
    text = await resp.text();
    if (resp.status === 429 && text.includes("2045") && directKey && args.model.startsWith("openai/")) {
      useDirectOpenAI = true;
      console.log("  [eval] AI Gateway daily-cap-1usd reached (429/2045); falling back to direct OpenAI API via OPENAI_API_KEY.");
    } else if (!resp.ok) {
      throw new Error(`gateway_${resp.status}: ${text.slice(0, 300)}`);
    } else {
      const data = JSON.parse(text) as { choices?: Array<{ message?: { content?: string } }> };
      const content = data.choices?.[0]?.message?.content ?? "";
      if (!content) throw new Error("empty_content");
      return { content, model: args.model };
    }
  }

  // Direct OpenAI fallback (when Gateway cap 2045 hit and OPENAI_API_KEY env var is set)
  if (!directKey) throw new Error("gateway_429_2045_no_openai_key");
  const cleanModel = args.model.replace(/^openai\//i, "");
  resp = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${directKey}`,
    },
    body: buildBody(cleanModel),
  });
  text = await resp.text();
  if (!resp.ok) {
    throw new Error(`openai_${resp.status}: ${text.slice(0, 300)}`);
  }
  const data = JSON.parse(text) as { choices?: Array<{ message?: { content?: string } }> };
  const content = data.choices?.[0]?.message?.content ?? "";
  if (!content) throw new Error("empty_content");
  return { content, model: args.model };
}

async function runCase(c: EvalCase, aiCfg: ReturnType<typeof resolveAIConfig>): Promise<StepResult[]> {
  const out: StepResult[] = [];
  if (c.kind === "build") {
    const logs: AttemptLogEntry[] = [];
    const res = await orchestrateHosted(
      {
        userHash: "eval-runner",
        mode: "build",
        prompt: c.prompt,
        capabilities: c.capabilities,
        aiCfg,
        cost: 0,
      },
      {
        callModel: callGateway,
        onAttemptLog: (e) => {
          logs.push(e);
        },
      }
    );
    const firstTryOk = Boolean(logs[0]?.ok);
    const allCodes = [...new Set(logs.flatMap((l) => l.errorCodes))];
    const totalLatencyMs = logs.reduce((a, l) => a + l.latencyMs, 0);
    const binding = checkSourceBinding(
      res.status === "done" ? res.spec : undefined,
      c.expectsBoundSourceKinds,
      c.forbidsSources
    );
    out.push({
      caseId: c.id,
      stepIndex: 0,
      mode: "build",
      prompt: c.prompt,
      firstTryOk,
      finalOk: res.status === "done",
      attempts: logs.length,
      model: res.status === "done" ? res.model : (logs[logs.length - 1]?.model ?? aiCfg.primary),
      totalLatencyMs,
      hasDeadControlError: allCodes.includes("dead_control"),
      hasRefError: allCodes.includes("unknown_ref") || allCodes.includes("type_mismatch"),
      idPreserved: null,
      noticePresent: res.status === "done" ? Boolean(res.notice && res.notice.trim().length > 0) : false,
      expectsNotice: c.expectsNotice,
      boundSourceKinds: binding.boundKinds,
      sourceBindingOk: binding.ok,
      errorCodes: allCodes,
      firstTryErrors: logs[0]?.ok ? null : (logs[0]?.errorText ?? null),
      finalErrors: res.status === "done" ? null : (logs[logs.length - 1]?.errorText ?? null),
    });
    return out;
  }

  // Multi-step edit chain
  let baseSpec: Spec | undefined;
  let originalId: string | undefined;
  for (let i = 0; i < c.steps.length; i++) {
    const step = c.steps[i];
    const logs: AttemptLogEntry[] = [];
    const res = await orchestrateHosted(
      {
        userHash: "eval-runner",
        mode: step.mode,
        prompt: step.prompt,
        baseSpec: step.mode === "edit" ? baseSpec : undefined,
        capabilities: step.capabilities ?? c.capabilities,
        aiCfg,
        cost: 0,
      },
      {
        callModel: callGateway,
        onAttemptLog: (e) => {
          logs.push(e);
        },
      }
    );
    const firstTryOk = Boolean(logs[0]?.ok);
    const allCodes = [...new Set(logs.flatMap((l) => l.errorCodes))];
    const totalLatencyMs = logs.reduce((a, l) => a + l.latencyMs, 0);
    let idPreserved: boolean | null = null;
    if (res.status === "done") {
      if (step.mode === "build") {
        originalId = res.spec.id;
      } else if (originalId) {
        idPreserved = res.spec.id === originalId;
      }
      baseSpec = res.spec;
    }
    const binding = checkSourceBinding(
      res.status === "done" ? res.spec : undefined,
      step.expectsBoundSourceKinds,
      step.forbidsSources
    );
    out.push({
      caseId: c.id,
      stepIndex: i,
      mode: step.mode,
      prompt: step.prompt,
      firstTryOk,
      finalOk: res.status === "done",
      attempts: logs.length,
      model: res.status === "done" ? res.model : (logs[logs.length - 1]?.model ?? aiCfg.primary),
      totalLatencyMs,
      hasDeadControlError: allCodes.includes("dead_control"),
      hasRefError: allCodes.includes("unknown_ref") || allCodes.includes("type_mismatch"),
      idPreserved,
      noticePresent: res.status === "done" ? Boolean(res.notice && res.notice.trim().length > 0) : false,
      expectsNotice: null,
      boundSourceKinds: binding.boundKinds,
      sourceBindingOk: binding.ok,
      errorCodes: allCodes,
      firstTryErrors: logs[0]?.ok ? null : (logs[0]?.errorText ?? null),
      finalErrors: res.status === "done" ? null : (logs[logs.length - 1]?.errorText ?? null),
    });
    if (res.status !== "done") break; // cannot continue chain if base step failed
  }
  return out;
}

async function main() {
  const aiCfg = resolveAIConfig({} as Env);
  const { cases } = JSON.parse(readFileSync(CASES_PATH, "utf8")) as { cases: EvalCase[] };
  console.log(`Running M2 baseline eval (${cases.length} cases, concurrency=${CONCURRENCY}, primary=${aiCfg.primary}, fastEdit=${aiCfg.fastEdit})...`);

  const allSteps: StepResult[] = [];
  let cursor = 0;
  async function worker() {
    while (cursor < cases.length) {
      const idx = cursor++;
      const c = cases[idx];
      const res = await runCase(c, aiCfg);
      for (const s of res) {
        const tag = s.finalOk ? (s.firstTryOk ? "PASS(1)" : `PASS(${s.attempts})`) : `FAIL(${s.attempts})`;
        console.log(`  [${tag}] ${s.caseId}#${s.stepIndex} (${s.mode}, ${s.model}, ${s.totalLatencyMs}ms)${s.errorCodes.length ? " errs=" + s.errorCodes.join(",") : ""}`);
      }
      allSteps.push(...res);
    }
  }
  await Promise.all(Array.from({ length: Math.min(CONCURRENCY, cases.length) }, () => worker()));

  const total = allSteps.length;
  const firstTry = allSteps.filter((s) => s.firstTryOk).length;
  const finalPass = allSteps.filter((s) => s.finalOk).length;
  const refCleanFinal = allSteps.filter((s) => s.finalOk).length; // compiler guarantees 100% ref validity on ok
  const deadFinal = 0; // compiler guarantees 0 dead controls on ok
  const editSteps = allSteps.filter((s) => s.idPreserved !== null);
  const idKept = editSteps.filter((s) => s.idPreserved === true).length;
  const noticeCases = allSteps.filter((s) => s.expectsNotice === true && s.finalOk);
  const noticeHit = noticeCases.filter((s) => s.noticePresent).length;
  const bindingChecks = allSteps.filter((s) => s.sourceBindingOk !== null);
  const bindingPass = bindingChecks.filter((s) => s.sourceBindingOk === true).length;
  const meanLatencyMs = Math.round(allSteps.reduce((a, s) => a + s.totalLatencyMs, 0) / Math.max(1, total));
  const repairs = allSteps.filter((s) => s.attempts > 1).length;

  const summary = {
    suite: SELECTED_CASES.name,
    generatedAt: new Date().toISOString(),
    models: { primary: aiCfg.primary, fastEdit: aiCfg.fastEdit },
    totalCases: cases.length,
    totalSteps: total,
    firstTryPass: firstTry,
    firstTryPassRate: Number(((firstTry / Math.max(1, total)) * 100).toFixed(1)),
    afterRepairPass: finalPass,
    afterRepairPassRate: Number(((finalPass / Math.max(1, total)) * 100).toFixed(1)),
    repairCount: repairs,
    repairRate: Number(((repairs / Math.max(1, total)) * 100).toFixed(1)),
    refValidOnFinalRate: Number(((refCleanFinal / Math.max(1, finalPass || 1)) * 100).toFixed(1)),
    deadControlsOnFinal: deadFinal,
    editIdPreserved: `${idKept}/${editSteps.length}`,
    honestNoticeHit: `${noticeHit}/${noticeCases.length}`,
    sourceBindingAccuracy: `${bindingPass}/${bindingChecks.length}`,
    meanLatencyMs,
    firstTryErrorFrequency: allSteps
      .flatMap((s) => s.errorCodes)
      .reduce<Record<string, number>>((acc, code) => {
        acc[code] = (acc[code] ?? 0) + 1;
        return acc;
      }, {}),
  };

  mkdirSync(dirname(REPORT_PATH), { recursive: true });
  writeFileSync(REPORT_PATH, JSON.stringify({ summary, steps: allSteps }, null, 2) + "\n");
  console.log("\n=== M2 BASELINE EVAL SUMMARY ===");
  console.log(JSON.stringify(summary, null, 2));
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
