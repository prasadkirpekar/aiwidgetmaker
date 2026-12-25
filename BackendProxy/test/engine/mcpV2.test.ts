import { describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { VALID_FIXTURES } from "../../src/engine/export/fixtures";
import { handleCreateImport, handleGetImport, handleOpenLandingPage } from "../../src/imports";
import { handleMCP } from "../../src/mcp";
import type { Env } from "../../src/types";

type StoredRow = {
  id: string;
  edit_token_hash: string;
  envelope_type: string;
  title: string;
  spec_json: string;
  snapshot_json: string;
  expires_at: string;
};

function makeMockEnv(overrides: Partial<Env> = {}): { env: Env; rows: Map<string, StoredRow> } {
  const rows = new Map<string, StoredRow>();
  const env: Env = {
    DB: {
      prepare(sql: string) {
        let bound: unknown[] = [];
        return {
          bind(...values: unknown[]) {
            bound = values;
            return this;
          },
          async first<T>() {
            if (sql.includes("FROM widget_imports WHERE id = ?")) {
              const id = String(bound[0] ?? "");
              const row = rows.get(id) ?? null;
              return row as unknown as T | null;
            }
            return null;
          },
          async all<T>() {
            return { results: [] as T[] };
          },
          async run() {
            if (sql.startsWith("INSERT INTO widget_imports")) {
              const [id, edit_token_hash, title, spec_json, snapshot_json, expires_at] = bound as string[];
              rows.set(id, {
                id,
                edit_token_hash,
                envelope_type: "widget",
                title,
                spec_json,
                snapshot_json,
                expires_at,
              });
              return { meta: { changes: 1 } };
            }
            if (sql.startsWith("UPDATE widget_imports")) {
              const [title, spec_json, snapshot_json, expires_at, id] = bound as string[];
              const existing = rows.get(id);
              if (existing) {
                rows.set(id, { ...existing, title, spec_json, snapshot_json, expires_at });
                return { meta: { changes: 1 } };
              }
              return { meta: { changes: 0 } };
            }
            return { meta: { changes: 0 } };
          },
        };
      },
    },
    AI: { async run() { return {}; } },
    ...overrides,
  };
  return { env, rows };
}

async function rpc(env: Env, method: string, params: Record<string, unknown> = {}) {
  const req = new Request("https://aiwidgetmaker.app/mcp", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ jsonrpc: "2.0", id: 1, method, params }),
  });
  const res = await handleMCP(req, env);
  return (await res.json()) as {
    result?: {
      tools?: Array<{ name: string; description: string; inputSchema: { properties: Record<string, unknown> } }>;
      isError?: boolean;
      content?: Array<{ type: string; text: string }>;
      structuredContent?: Record<string, unknown>;
    };
    error?: { code: number; message: string };
  };
}

const v1SeedPath = resolve(import.meta.dir, "../../scripts/templates_seed.json");
const sampleV1Template = (
  JSON.parse(readFileSync(v1SeedPath, "utf8")) as {
    templates: Array<{ title: string; spec: { spec: Record<string, unknown>; initialSnapshot: Record<string, unknown> } }>;
  }
).templates[0];

describe("MCP v2 integration & format flag", () => {
  it("defaults to v1 when MCP_DEFAULT_FORMAT is unset while accepting v2 explicitly", async () => {
    const { env } = makeMockEnv();

    // Default schema is v1
    const v1SchemaRes = await rpc(env, "tools/call", { name: "get_widget_schema", arguments: {} });
    const v1Schema = JSON.parse(v1SchemaRes.result!.content![0].text) as Record<string, unknown>;
    expect(v1Schema.format).not.toBe(2);

    // Explicit format: 2 returns v2 schema manifest
    const v2SchemaRes = await rpc(env, "tools/call", { name: "get_widget_schema", arguments: { format: 2 } });
    const v2Schema = JSON.parse(v2SchemaRes.result!.content![0].text) as Record<string, unknown>;
    expect(v2Schema.format).toBe(2);
    expect(Array.isArray(v2Schema.icons)).toBe(true);
    expect((v2Schema.icons as unknown[]).length).toBe(276);
    expect(v2Schema.jsonSchema).toBeTruthy();

    // v1 create_widget still succeeds and attaches previewV2 for the unified v2 JS engine
    const v1Create = await rpc(env, "tools/call", {
      name: "create_widget",
      arguments: {
        title: sampleV1Template.title,
        spec_json: JSON.stringify(sampleV1Template.spec.spec),
        initial_snapshot_json: JSON.stringify(sampleV1Template.spec.initialSnapshot),
      },
    });
    expect(v1Create.result!.isError).toBe(false);
    const sc = v1Create.result!.structuredContent!;
    expect(sc.format).toBe(1);
    const previewV2 = sc.previewV2 as { spec: { format: number } } | undefined;
    expect(previewV2?.spec?.format).toBe(2);

    // v2 create_widget works automatically even when default format is 1
    const v2Spec = VALID_FIXTURES[0].spec;
    const v2Create = await rpc(env, "tools/call", {
      name: "create_widget",
      arguments: {
        spec_json: JSON.stringify(v2Spec),
      },
    });
    expect(v2Create.result!.isError).toBe(false);
    expect(v2Create.result!.structuredContent!.format).toBe(2);
  });

  it("defaults to v2 when MCP_DEFAULT_FORMAT='2' and round-trips create -> get -> update", async () => {
    const { env } = makeMockEnv({ MCP_DEFAULT_FORMAT: "2" });

    const listRes = await rpc(env, "tools/list");
    const createTool = listRes.result!.tools!.find((t) => t.name === "create_widget")!;
    expect(createTool.description).toContain("format: 2");
    expect(createTool.inputSchema.properties.state_json).toBeTruthy();

    const schemaRes = await rpc(env, "tools/call", { name: "get_widget_schema", arguments: {} });
    const schemaObj = JSON.parse(schemaRes.result!.content![0].text) as Record<string, unknown>;
    expect(schemaObj.format).toBe(2);

    const fixSpec = VALID_FIXTURES.find((f) => f.id === "01-tozai-manual")!.spec;
    const createdRes = await rpc(env, "tools/call", {
      name: "create_widget",
      arguments: {
        spec_json: JSON.stringify(fixSpec),
        state_json: JSON.stringify({ values: { delayMin: 5 } }),
      },
    });
    expect(createdRes.result!.isError).toBe(false);
    const created = JSON.parse(createdRes.result!.content![0].text) as { id: string; edit_token: string; format: number };
    expect(created.format).toBe(2);

    const fetchedRes = await rpc(env, "tools/call", {
      name: "get_widget",
      arguments: { id: created.id },
    });
    const fetched = JSON.parse(fetchedRes.result!.content![0].text) as {
      format: number;
      state: { values: { delayMin: number } };
    };
    expect(fetched.format).toBe(2);
    expect(fetched.state.values.delayMin).toBe(5);

    // Update preserving existing state when state_json is omitted
    const updatedRes = await rpc(env, "tools/call", {
      name: "update_widget",
      arguments: {
        id: created.id,
        edit_token: created.edit_token,
        title: "Tozai Express",
        spec_json: JSON.stringify({ ...fixSpec, title: "Tozai Express" }),
      },
    });
    expect(updatedRes.result!.isError).toBe(false);
    expect(updatedRes.result!.structuredContent!.title).toBe("Tozai Express");
    expect((updatedRes.result!.structuredContent!.state as { values: { delayMin: number } }).values.delayMin).toBe(5);

    // Update with new state key and omitted id: preserves spec.id and reconciles new state keys cleanly
    const specWithoutId = structuredClone(fixSpec) as Record<string, unknown>;
    delete specWithoutId.id;
    (specWithoutId.state as Array<Record<string, unknown>>).push({
      key: "note",
      type: "text",
      initial: "Ready",
    });
    const reconciledRes = await rpc(env, "tools/call", {
      name: "update_widget",
      arguments: {
        id: created.id,
        edit_token: created.edit_token,
        spec_json: JSON.stringify(specWithoutId),
      },
    });
    expect(reconciledRes.result!.isError).toBe(false);
    const recSpec = reconciledRes.result!.structuredContent!.spec as { id: string };
    const recState = reconciledRes.result!.structuredContent!.state as { values: Record<string, unknown> };
    expect(recSpec.id).toBe(fixSpec.id);
    expect(recState.values.delayMin).toBe(5);
    expect(recState.values.note).toBe("Ready");

    // Invalid edit_token returns structured error_code
    const badTokenRes = await rpc(env, "tools/call", {
      name: "update_widget",
      arguments: {
        id: created.id,
        edit_token: "wrong-token",
        spec_json: JSON.stringify(fixSpec),
      },
    });
    expect(badTokenRes.result!.isError).toBe(true);
    const badTokenBody = JSON.parse(badTokenRes.result!.content![0].text) as { error_code?: string };
    expect(badTokenBody.error_code).toBe("invalid_edit_token");

    // get_widget_schema exposes live iOS source manifests (excluding disabled health)
    const schemaAgain = await rpc(env, "tools/call", {
      name: "get_widget_schema",
      arguments: { format: 2 },
    });
    const schemaPayload = JSON.parse(schemaAgain.result!.content![0].text) as {
      sources: Array<{ kind: string }>;
    };
    const kinds = schemaPayload.sources.map((s) => s.kind);
    expect(kinds).toContain("weather");
    expect(kinds).toContain("calendar");
    expect(kinds).toContain("reminders");
    expect(kinds).not.toContain("health");
  });

  it("rejects invalid v2 specs with structured compiler errors", async () => {
    const { env } = makeMockEnv({ MCP_DEFAULT_FORMAT: "2" });

    // Unknown icon + dead refresh button without sources + broken placeholder ref
    const badSpec = {
      format: 2,
      id: "bad-mcp-test",
      title: "Bad Widget",
      family: "medium",
      style: { theme: "cobalt" },
      state: [],
      sources: [],
      layout: {
        shell: "heroMetric",
        slots: {
          header: { type: "icon", name: "not-a-real-icon" },
          primary: { type: "text", content: "{missingKey}", style: "metric" },
          actions: { type: "actionButton", label: "Refresh", action: { type: "refresh" } },
        },
      },
    };
    const res = await rpc(env, "tools/call", {
      name: "create_widget",
      arguments: { spec_json: JSON.stringify(badSpec) },
    });
    expect(res.result!.isError).toBe(true);
    const body = JSON.parse(res.result!.content![0].text) as {
      ok: boolean;
      errors: string[];
      compile_errors: Array<{ code: string; path: string }>;
    };
    expect(body.ok).toBe(false);
    expect(body.errors.length).toBeGreaterThan(0);
    expect(body.errors[0]).toMatch(/^\[[a-z_]+\]/);
    expect(Array.isArray(body.compile_errors)).toBe(true);
  });

  it("serves REST import create/get and standalone /open/:id HTML for both v1 and v2", async () => {
    const { env } = makeMockEnv();

    // v2 import
    const v2Req = new Request("https://api.aiwidgetmaker.app/v1/imports", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        spec: VALID_FIXTURES[0].spec,
        state: { values: { delayMin: 3 } },
      }),
    });
    const v2Create = await handleCreateImport(v2Req, env);
    expect(v2Create.status).toBe(201);
    const v2CreatedJson = (await v2Create.json()) as { id: string };

    const v2Get = await handleGetImport(env, v2CreatedJson.id);
    expect(v2Get.status).toBe(200);
    const v2GetJson = (await v2Get.json()) as { format: number; state: { values: { delayMin: number } } };
    expect(v2GetJson.format).toBe(2);
    expect(v2GetJson.state.values.delayMin).toBe(3);

    const v2Open = await handleOpenLandingPage(env, v2CreatedJson.id);
    expect(v2Open.status).toBe(200);
    const v2Html = await v2Open.text();
    expect(v2Html).toContain("Material+Symbols+Rounded");
    expect(v2Html).toContain('"format":2');

    // v1 import
    const v1Req = new Request("https://api.aiwidgetmaker.app/v1/imports", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        title: sampleV1Template.title,
        spec: sampleV1Template.spec.spec,
        initialSnapshot: sampleV1Template.spec.initialSnapshot,
      }),
    });
    const v1Create = await handleCreateImport(v1Req, env);
    expect(v1Create.status).toBe(201);
    const v1CreatedJson = (await v1Create.json()) as { id: string };

    const v1Open = await handleOpenLandingPage(env, v1CreatedJson.id);
    expect(v1Open.status).toBe(200);
    const v1Html = await v1Open.text();
    expect(v1Html).toContain("previewV2");
  });
});
