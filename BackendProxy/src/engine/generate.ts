import type { ResolvedAIConfig } from "../types";
import { compile, type CompileError, type CompileWarning } from "./compile";
import type { WidgetState } from "./runtime";
import { buildRepairPrompts, buildSystemPrompt, buildUserPrompt } from "./prompts";
import {
  buildProviderRelayRequest,
  extractProviderOutput,
  type ProviderID,
  type ProviderRelayRequest,
} from "./providers";
import { selectHostedModel } from "./routing";
import type { Capabilities, Spec } from "./schema";

export const MAX_GENERATION_ATTEMPTS = 3; // 1 initial + up to 2 repairs
export const SESSION_TTL_MINUTES = 10;

export type AttemptLogEntry = {
  sessionId: string;
  userHash: string;
  mode: "build" | "edit";
  engine: "hosted" | "byok";
  model: string;
  attempt: number;
  isRepair: boolean;
  cacheHit: boolean;
  prompt: string;
  responseJson: string;
  latencyMs: number;
  ok: boolean;
  errorCodes: string[];
  errorText: string | null;
};

export type GenerateDoneResponse = {
  status: "done";
  sessionId: string;
  spec: Spec;
  state: WidgetState;
  notice: string | null;
  warnings: CompileWarning[];
  model: string;
  attempt: number;
  cacheHit: boolean;
  creditsDeducted: number;
  remainingBalance?: number;
};

export type GenerateRelayResponse = {
  status: "relay";
  sessionId: string;
  phase: string;
  attempt: number;
  request: ProviderRelayRequest;
};

export type GenerateFailedResponse = {
  status: "failed";
  sessionId: string;
  code: string;
  message: string;
  errors?: CompileError[];
  creditsDeducted: 0;
};

export type GenerationSessionRecord = {
  id: string;
  user_hash: string;
  mode: "build" | "edit";
  engine: "byok";
  provider: ProviderID;
  model: string;
  prompt: string;
  base_spec_json: string | null;
  capabilities_json: string | null;
  attempt: number;
  schema_fallback: number;
  last_output: string | null;
  last_errors_json: string | null;
  created_at?: string;
  expires_at: string;
};

export interface SessionStore {
  create(session: GenerationSessionRecord): Promise<void>;
  get(id: string, userHash: string): Promise<GenerationSessionRecord | null>;
  update(session: GenerationSessionRecord): Promise<void>;
  delete(id: string): Promise<void>;
  pruneExpired?(): Promise<void>;
}

export function newSessionId(): string {
  const bytes = new Uint8Array(12);
  crypto.getRandomValues(bytes);
  return "ses_" + Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
}

function summarizeErrors(errors: CompileError[]): { codes: string[]; text: string } {
  const codes = [...new Set(errors.map((e) => e.code))];
  const text = errors
    .slice(0, 6)
    .map((e) => `${e.code}@${e.path}: ${e.message}`)
    .join(" | ")
    .slice(0, 600);
  return { codes, text };
}

function sanitizeErrorsForByokLog(errors: CompileError[]): { codes: string[]; text: string } {
  const codes = [...new Set(errors.map((e) => e.code))];
  const text = errors
    .slice(0, 8)
    .map((e) => `${e.code}@${e.path}`)
    .join(",")
    .slice(0, 400);
  return { codes, text };
}

export type HostedOrchestratorInput = {
  sessionId?: string;
  userHash: string;
  mode: "build" | "edit";
  prompt: string;
  baseSpec?: Spec;
  capabilities?: Capabilities;
  aiCfg: ResolvedAIConfig;
  cost: number;
};

export type HostedOrchestratorDeps = {
  callModel: (args: {
    model: string;
    affinityKey: string;
    systemPrompt: string;
    userPrompt: string;
    attempt: number;
  }) => Promise<{ content: string; model: string }>;
  deductCredits?: (cost: number) => Promise<{ ok: boolean; remaining: number }>;
  onAttemptLog?: (entry: AttemptLogEntry) => void | Promise<void>;
};

export async function orchestrateHosted(
  input: HostedOrchestratorInput,
  deps: HostedOrchestratorDeps
): Promise<GenerateDoneResponse | GenerateFailedResponse> {
  const sessionId = input.sessionId ?? newSessionId();
  const baseSysPrompt = buildSystemPrompt({
    mode: input.mode,
    capabilities: input.capabilities,
  });
  const baseUserPrompt = buildUserPrompt({
    mode: input.mode,
    prompt: input.prompt,
    baseSpec: input.baseSpec,
  });

  let lastOutput = "";
  let lastErrors: CompileError[] = [];
  let lastModel = input.aiCfg.primary;

  for (let attempt = 1; attempt <= MAX_GENERATION_ATTEMPTS; attempt++) {
    const isRepair = attempt > 1;
    const routing = selectHostedModel(
      input.aiCfg,
      isRepair ? "repair" : input.mode,
      input.prompt
    );
    const reqPrompts = isRepair
      ? buildRepairPrompts({
          mode: input.mode,
          prompt: input.prompt,
          baseSpec: input.baseSpec,
          capabilities: input.capabilities,
          failingOutput: lastOutput,
          errors: lastErrors,
        })
      : { systemPrompt: baseSysPrompt, userPrompt: baseUserPrompt };

    const startedAt = Date.now();
    let modelOut: { content: string; model: string };
    try {
      modelOut = await deps.callModel({
        model: routing.model,
        affinityKey: routing.affinityKey,
        systemPrompt: reqPrompts.systemPrompt,
        userPrompt: reqPrompts.userPrompt,
        attempt,
      });
    } catch (err) {
      const msg = String((err as Error)?.message || err).slice(0, 300);
      await deps.onAttemptLog?.({
        sessionId,
        userHash: input.userHash,
        mode: input.mode,
        engine: "hosted",
        model: routing.model,
        attempt,
        isRepair,
        cacheHit: false,
        prompt: input.prompt,
        responseJson: "",
        latencyMs: Date.now() - startedAt,
        ok: false,
        errorCodes: ["provider_error"],
        errorText: msg,
      });
      return {
        status: "failed",
        sessionId,
        code: "provider_error",
        message: "Widget AI is temporarily unavailable. No credits were deducted.",
        creditsDeducted: 0,
      };
    }

    lastOutput = modelOut.content;
    lastModel = modelOut.model;
    const compiled = compile(modelOut.content, {
      mode: input.mode,
      prompt: input.prompt,
      baseSpec: input.baseSpec,
      capabilities: input.capabilities,
    });
    const latencyMs = Date.now() - startedAt;

    if (compiled.ok) {
      let remainingBalance: number | undefined;
      if (deps.deductCredits && input.cost > 0) {
        const ded = await deps.deductCredits(input.cost);
        if (!ded.ok) {
          return {
            status: "failed",
            sessionId,
            code: "insufficient_credits",
            message: "Insufficient credits.",
            creditsDeducted: 0,
          };
        }
        remainingBalance = ded.remaining;
      }

      await deps.onAttemptLog?.({
        sessionId,
        userHash: input.userHash,
        mode: input.mode,
        engine: "hosted",
        model: lastModel,
        attempt,
        isRepair,
        cacheHit: false,
        prompt: input.prompt,
        responseJson: JSON.stringify(compiled.spec),
        latencyMs,
        ok: true,
        errorCodes: [],
        errorText: null,
      });

      return {
        status: "done",
        sessionId,
        spec: compiled.spec,
        state: compiled.state,
        notice: compiled.notice,
        warnings: compiled.warnings,
        model: lastModel,
        attempt,
        cacheHit: false,
        creditsDeducted: input.cost,
        remainingBalance,
      };
    }

    lastErrors = compiled.errors;
    const sum = summarizeErrors(compiled.errors);
    await deps.onAttemptLog?.({
      sessionId,
      userHash: input.userHash,
      mode: input.mode,
      engine: "hosted",
      model: lastModel,
      attempt,
      isRepair,
      cacheHit: false,
      prompt: input.prompt,
      responseJson: lastOutput,
      latencyMs,
      ok: false,
      errorCodes: sum.codes,
      errorText: sum.text,
    });
  }

  return {
    status: "failed",
    sessionId,
    code: "generation_failed",
    message: "Couldn't generate a valid widget layout after multiple tries. No credits were deducted.",
    errors: lastErrors.slice(0, 6),
    creditsDeducted: 0,
  };
}

export async function startByokSession(
  input: {
    userHash: string;
    mode: "build" | "edit";
    provider: ProviderID;
    model: string;
    prompt: string;
    baseSpec?: Spec;
    capabilities?: Capabilities;
  },
  store: SessionStore
): Promise<GenerateRelayResponse> {
  if (store.pruneExpired) await store.pruneExpired().catch(() => {});

  const sessionId = newSessionId();
  const expiresAt = new Date(Date.now() + SESSION_TTL_MINUTES * 60_000).toISOString();
  const record: GenerationSessionRecord = {
    id: sessionId,
    user_hash: input.userHash,
    mode: input.mode,
    engine: "byok",
    provider: input.provider,
    model: input.model,
    prompt: input.prompt,
    base_spec_json: input.baseSpec ? JSON.stringify(input.baseSpec) : null,
    capabilities_json: input.capabilities ? JSON.stringify(input.capabilities) : null,
    attempt: 1,
    schema_fallback: 0,
    last_output: null,
    last_errors_json: null,
    expires_at: expiresAt,
  };
  await store.create(record);

  const systemPrompt = buildSystemPrompt({
    mode: input.mode,
    capabilities: input.capabilities,
  });
  const userPrompt = buildUserPrompt({
    mode: input.mode,
    prompt: input.prompt,
    baseSpec: input.baseSpec,
  });

  const request = buildProviderRelayRequest({
    provider: input.provider,
    model: input.model,
    systemPrompt,
    userPrompt,
    useSchema: input.provider !== "custom",
  });

  return {
    status: "relay",
    sessionId,
    phase: "Designing with Widget AI…",
    attempt: 1,
    request,
  };
}

export async function continueByokSession(
  input: {
    sessionId: string;
    userHash: string;
    providerStatus: number;
    providerBody: unknown;
  },
  store: SessionStore,
  onAttemptLog?: (entry: AttemptLogEntry) => void | Promise<void>
): Promise<GenerateDoneResponse | GenerateRelayResponse | GenerateFailedResponse> {
  const session = await store.get(input.sessionId, input.userHash);
  if (!session) {
    return {
      status: "failed",
      sessionId: input.sessionId,
      code: "session_not_found",
      message: "Generation session expired or was not found.",
      creditsDeducted: 0,
    };
  }
  if (Date.parse(session.expires_at) < Date.now()) {
    await store.delete(session.id);
    return {
      status: "failed",
      sessionId: session.id,
      code: "session_expired",
      message: "Generation session expired. Please try again.",
      creditsDeducted: 0,
    };
  }

  const baseSpec = session.base_spec_json
    ? (JSON.parse(session.base_spec_json) as Spec)
    : undefined;
  const capabilities = session.capabilities_json
    ? (JSON.parse(session.capabilities_json) as Capabilities)
    : undefined;

  // Automatic schema fallback on attempt 1 if provider rejects strict JSON Schema (HTTP >= 400)
  if (input.providerStatus >= 400) {
    if (session.attempt === 1 && session.schema_fallback === 0 && session.provider !== "custom") {
      session.schema_fallback = 1;
      await store.update(session);
      await onAttemptLog?.({
        sessionId: session.id,
        userHash: session.user_hash,
        mode: session.mode,
        engine: "byok",
        model: session.model,
        attempt: session.attempt,
        isRepair: false,
        cacheHit: false,
        prompt: "[byok-redacted]",
        responseJson: "{}",
        latencyMs: 0,
        ok: false,
        errorCodes: ["schema_fallback"],
        errorText: `http_${input.providerStatus}`,
      });
      const request = buildProviderRelayRequest({
        provider: session.provider,
        model: session.model,
        systemPrompt: buildSystemPrompt({ mode: session.mode, capabilities }),
        userPrompt: buildUserPrompt({ mode: session.mode, prompt: session.prompt, baseSpec }),
        useSchema: false,
      });
      return {
        status: "relay",
        sessionId: session.id,
        phase: "Designing with Widget AI…",
        attempt: 1,
        request,
      };
    }

    await store.delete(session.id);
    await onAttemptLog?.({
      sessionId: session.id,
      userHash: session.user_hash,
      mode: session.mode,
      engine: "byok",
      model: session.model,
      attempt: session.attempt,
      isRepair: session.attempt > 1,
      cacheHit: false,
      prompt: "[byok-redacted]",
      responseJson: "{}",
      latencyMs: 0,
      ok: false,
      errorCodes: [`provider_http_${input.providerStatus}`],
      errorText: `http_${input.providerStatus}`,
    });
    return {
      status: "failed",
      sessionId: session.id,
      code: "provider_error",
      message: `Your AI provider returned HTTP ${input.providerStatus}. Check your API key or selected model.`,
      creditsDeducted: 0,
    };
  }

  const rawText = extractProviderOutput(session.provider, input.providerBody);
  const compiled = compile(rawText, {
    mode: session.mode,
    prompt: session.prompt,
    baseSpec,
    capabilities,
  });

  if (compiled.ok) {
    await store.delete(session.id);
    await onAttemptLog?.({
      sessionId: session.id,
      userHash: session.user_hash,
      mode: session.mode,
      engine: "byok",
      model: session.model,
      attempt: session.attempt,
      isRepair: session.attempt > 1,
      cacheHit: false,
      prompt: "[byok-redacted]",
      responseJson: "{}",
      latencyMs: 0,
      ok: true,
      errorCodes: [],
      errorText: null,
    });
    return {
      status: "done",
      sessionId: session.id,
      spec: compiled.spec,
      state: compiled.state,
      notice: compiled.notice,
      warnings: compiled.warnings,
      model: session.model,
      attempt: session.attempt,
      cacheHit: false,
      creditsDeducted: 0,
    };
  }

  // Strictly redacted BYOK failure log
  const sanitized = sanitizeErrorsForByokLog(compiled.errors);
  await onAttemptLog?.({
    sessionId: session.id,
    userHash: session.user_hash,
    mode: session.mode,
    engine: "byok",
    model: session.model,
    attempt: session.attempt,
    isRepair: session.attempt > 1,
    cacheHit: false,
    prompt: "[byok-redacted]",
    responseJson: "{}",
    latencyMs: 0,
    ok: false,
    errorCodes: sanitized.codes,
    errorText: sanitized.text,
  });

  if (session.attempt >= MAX_GENERATION_ATTEMPTS) {
    await store.delete(session.id);
    return {
      status: "failed",
      sessionId: session.id,
      code: "generation_failed",
      message: "Couldn't produce a valid widget after 3 attempts with your selected model.",
      errors: compiled.errors.slice(0, 6),
      creditsDeducted: 0,
    };
  }

  const nextAttempt = session.attempt + 1;
  session.attempt = nextAttempt;
  session.last_output = rawText.slice(0, 8000);
  session.last_errors_json = JSON.stringify(compiled.errors.slice(0, 12));
  await store.update(session);

  const repairPrompts = buildRepairPrompts({
    mode: session.mode,
    prompt: session.prompt,
    baseSpec,
    capabilities,
    failingOutput: rawText,
    errors: compiled.errors,
  });

  const request = buildProviderRelayRequest({
    provider: session.provider,
    model: session.model,
    systemPrompt: repairPrompts.systemPrompt,
    userPrompt: repairPrompts.userPrompt,
    useSchema: session.schema_fallback === 0 && session.provider !== "custom",
  });

  return {
    status: "relay",
    sessionId: session.id,
    phase: "Polishing layout fit…",
    attempt: nextAttempt,
    request,
  };
}
