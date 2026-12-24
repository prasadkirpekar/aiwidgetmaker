import { describe, expect, it } from "bun:test";
import { VALID_FIXTURES } from "../../src/engine/export/fixtures";
import {
  continueByokSession,
  orchestrateHosted,
  startByokSession,
  type AttemptLogEntry,
  type GenerationSessionRecord,
  type SessionStore,
} from "../../src/engine/generate";
import { resolveAIConfig, type Env } from "../../src/types";

function makeMemoryStore(): { store: SessionStore; sessions: Map<string, GenerationSessionRecord> } {
  const sessions = new Map<string, GenerationSessionRecord>();
  const store: SessionStore = {
    async create(s) {
      sessions.set(s.id, { ...s });
    },
    async get(id, userHash) {
      const s = sessions.get(id);
      if (!s || s.user_hash !== userHash) return null;
      return { ...s };
    },
    async update(s) {
      sessions.set(s.id, { ...s });
    },
    async delete(id) {
      sessions.delete(id);
    },
  };
  return { store, sessions };
}

function validEnvelope(overrides: Record<string, unknown> = {}): string {
  const spec = { ...structuredClone(VALID_FIXTURES[0].spec), ...overrides };
  return JSON.stringify({
    designBrief: {
      palette: "Cobalt plum",
      voice: "geometric",
      hero: "Delay metric",
      interaction: "Stepper",
    },
    notice: "Live transit data isn't connected yet.",
    spec,
  });
}

describe("hosted orchestrator", () => {
  const aiCfg = resolveAIConfig({} as Env);

  it("single-pass success deducts credits once and logs ok", async () => {
    const logs: AttemptLogEntry[] = [];
    let deducted = 0;
    let calls = 0;

    const res = await orchestrateHosted(
      { userHash: "u1", mode: "build", prompt: "Tozai delay", aiCfg, cost: 3 },
      {
        callModel: async () => {
          calls++;
          return { content: validEnvelope(), model: "openai/gpt-5.4" };
        },
        deductCredits: async (c) => {
          deducted += c;
          return { ok: true, remaining: 6 };
        },
        onAttemptLog: (e) => {
          logs.push(e);
        },
      }
    );

    expect(res.status).toBe("done");
    if (res.status !== "done") return;
    expect(calls).toBe(1);
    expect(deducted).toBe(3);
    expect(res.remainingBalance).toBe(6);
    expect(logs.length).toBe(1);
    expect(logs[0].ok).toBe(true);
    expect(logs[0].attempt).toBe(1);
  });

  it("repairs 1st-try failure with baseSpec + structured errors and deducts credits once", async () => {
    const logs: AttemptLogEntry[] = [];
    const seenPrompts: string[] = [];
    let deducted = 0;
    const base = structuredClone(VALID_FIXTURES[0].spec);
    base.id = "w-keep-id";

    const res = await orchestrateHosted(
      { userHash: "u1", mode: "edit", prompt: "Redesign to track delay", baseSpec: base, aiCfg, cost: 1 },
      {
        callModel: async ({ userPrompt, attempt }) => {
          seenPrompts.push(userPrompt);
          if (attempt === 1) return { content: "not valid json", model: "openai/gpt-5.4" };
          return { content: validEnvelope({ id: "w-wrong-id", family: "large" }), model: "openai/gpt-5.4" };
        },
        deductCredits: async (c) => {
          deducted += c;
          return { ok: true, remaining: 8 };
        },
        onAttemptLog: (e) => {
          logs.push(e);
        },
      }
    );

    expect(res.status).toBe("done");
    if (res.status !== "done") return;
    expect(res.attempt).toBe(2);
    expect(res.spec.id).toBe("w-keep-id");
    expect(res.spec.family).toBe("medium");
    expect(res.warnings.some((w) => w.code === "id_pinned")).toBe(true);
    expect(deducted).toBe(1);
    expect(seenPrompts[1]).toContain("[parse]");
    expect(seenPrompts[1]).toContain("w-keep-id");
    expect(logs.map((l) => l.ok)).toEqual([false, true]);
  });

  it("deducts 0 credits when all 3 attempts fail", async () => {
    const logs: AttemptLogEntry[] = [];
    let deducted = 0;
    const res = await orchestrateHosted(
      { userHash: "u1", mode: "build", prompt: "Broken", aiCfg, cost: 3 },
      {
        callModel: async () => ({ content: "still broken", model: "openai/gpt-5.4" }),
        deductCredits: async (c) => {
          deducted += c;
          return { ok: true, remaining: 0 };
        },
        onAttemptLog: (e) => {
          logs.push(e);
        },
      }
    );

    expect(res.status).toBe("failed");
    expect(res.creditsDeducted).toBe(0);
    expect(deducted).toBe(0);
    expect(logs.length).toBe(3);
  });
});

describe("BYOK relay orchestrator", () => {
  it("runs repair relay round-trip, deletes session on completion, and redacts logs", async () => {
    const { store, sessions } = makeMemoryStore();
    const logs: AttemptLogEntry[] = [];

    const start = await startByokSession(
      {
        userHash: "u-byok",
        mode: "build",
        provider: "openai",
        model: "gpt-5.4",
        prompt: "Secret personal prompt",
      },
      store
    );
    expect(start.status).toBe("relay");
    expect(start.attempt).toBe(1);
    expect(sessions.size).toBe(1);

    // Attempt 1 returns invalid output
    const step2 = await continueByokSession(
      {
        sessionId: start.sessionId,
        userHash: "u-byok",
        providerStatus: 200,
        providerBody: { choices: [{ message: { content: "oops" } }] },
      },
      store,
      (e) => {
        logs.push(e);
      }
    );
    expect(step2.status).toBe("relay");
    if (step2.status !== "relay") return;
    expect(step2.attempt).toBe(2);

    // Attempt 2 succeeds
    const done = await continueByokSession(
      {
        sessionId: start.sessionId,
        userHash: "u-byok",
        providerStatus: 200,
        providerBody: { choices: [{ message: { content: validEnvelope() } }] },
      },
      store,
      (e) => {
        logs.push(e);
      }
    );
    expect(done.status).toBe("done");
    expect(sessions.size).toBe(0); // cleaned up!
    expect(logs.every((l) => l.prompt === "[byok-redacted]")).toBe(true);
    expect(logs.every((l) => l.responseJson === "{}")).toBe(true);
    expect(logs[0].errorCodes).toEqual(["parse"]);
    expect(logs[1].ok).toBe(true);
  });

  it("retries attempt 1 with useSchema=false on provider HTTP 400 without consuming a repair attempt", async () => {
    const { store } = makeMemoryStore();
    const start = await startByokSession(
      {
        userHash: "u-byok2",
        mode: "build",
        provider: "gemini",
        model: "gemini-3.8-flash",
        prompt: "Tozai delay",
      },
      store
    );
    const firstGen = start.request.body.generationConfig as Record<string, unknown>;
    expect(firstGen.responseMimeType).toBe("application/json");
    expect(firstGen.responseJsonSchema).toBeUndefined();

    const retry = await continueByokSession(
      {
        sessionId: start.sessionId,
        userHash: "u-byok2",
        providerStatus: 400,
        providerBody: { error: { message: "schema rejected" } },
      },
      store
    );
    expect(retry.status).toBe("relay");
    if (retry.status !== "relay") return;
    expect(retry.attempt).toBe(1); // NOT incremented!
    const retryGen = retry.request.body.generationConfig as Record<string, unknown>;
    expect(retryGen.responseJsonSchema).toBeUndefined();
    expect(retryGen.responseMimeType).toBeUndefined();
  });
});
