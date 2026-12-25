// Stateless Streamable HTTP MCP server for ChatGPT & Claude.
// Public import API, /open landing page, AASA, and OpenAI challenge live in ./imports.ts.

import { sha256Hex } from "./auth";
import { SIZE_PROFILES, checkDesignWarnings } from "./designCheck";
import { compile } from "./engine/compile";
import { convertV1ToV2 } from "./engine/convertV1";
import { canonicalJsonSchema } from "./engine/export/jsonSchema";
import { buildSchemaCatalog } from "./engine/prompts/catalog";
import { GOLDEN_EXAMPLES_V2 } from "./engine/prompts/examples";
import { initialState, reconcileState } from "./engine/runtime";
import { ICON_NAMES, type Capabilities, type Spec, type StateType } from "./engine/schema";
import { BUILTIN_SOURCE_MANIFESTS } from "./sources/manifests";
import { checkLayoutFit } from "./engine/compile/layoutFit";
import { normalizeWidgetResponse } from "./normalize";
import {
  PREVIEW_MIME_TYPE,
  PREVIEW_RESOURCE_URI,
  buildPreviewAppHTML,
} from "./preview";
import { EXAMPLE_WIDGETS_V2, SHARED_SPEC_RULES } from "./prompts";
import { THEME_SWATCHES } from "./themes";
import { resolveMcpDefaultFormat, type Env, type ExecutionContext } from "./types";
import { buildCapabilityManifest, buildWidgetJsonSchema } from "./schemaManifest";
import { validateWidgetSpecObject } from "./validate";
import FONTS_REGISTRY from "../../shared/fonts.json";

const IMPORT_TTL_HOURS = 24;
const MAX_SPEC_BYTES = 24_000;
const MAX_SNAPSHOT_BYTES = 16_000;
const MAX_MCP_BODY_BYTES = 40_000;
const SPEC_ID_RE = /^[a-z][a-z0-9-]{2,47}$/;
const MCP_SERVER_INFO = {
  name: "ai-widget-maker",
  version: "1.3.0",
};

const V2_MCP_RULES = [
  "Return a WidgetSpec JSON object with format: 2, title (<=32 chars), family (small|medium|large), style, state[], optional derived[], optional sources[], and layout.",
  "Use semantic icon names from icons[] OR any Apple SF Symbol prefixed with 'sf:' (e.g. 'sf:figure.run'). Colors accept semantic tokens OR #RRGGBB hex.",
  "All data lives in typed state[] entries; read data in text/badge/accessory ONLY via {key} placeholders. Numeric goals accept either a numeric key or a positive number literal.",
  "daysUntil(date) computes signed LOCAL calendar days (>0 future, 0 today, <0 past), and local countdown/calendar widgets auto-refresh at local midnight.",
  "For layout.shell='stack', include ONLY slots.primary.",
  "Every interactive control must mutate rendered state or open a safe https:// URL. Do NOT include refresh{} unless spec.sources is non-empty.",
  "Check sources[] manifests before binding live sources; do NOT bind calendar/reminders unless the user explicitly asked about calendar, meetings, schedule, or reminders.",
];

const LIVE_IOS_SOURCE_MANIFESTS = BUILTIN_SOURCE_MANIFESTS.filter(
  (m) => m.platforms.includes("ios") && m.kind !== "health"
);

const PREVIEW_TOOL_META = {
  ui: { resourceUri: PREVIEW_RESOURCE_URI },
  "openai/outputTemplate": PREVIEW_RESOURCE_URI,
};

function buildMcpTools(defaultFormat: 1 | 2) {
  const isV2 = defaultFormat === 2;
  return [
    {
      name: "get_widget_schema",
      title: "Get Widget Schema",
      description: isV2
        ? "Return the Widget Engine v2 JSON schema (format: 2), semantic icons, fonts, themes, node/action catalog, rules, and golden examples. Always call this before create_widget."
        : "Return the declarative AI Widget Maker JSON schema, node types, actions, size budgets, curated themes, and 3 high-craft example widgets. Always call this before create_widget.",
      inputSchema: {
        type: "object",
        properties: {
          format: {
            type: "integer",
            enum: [1, 2],
            description: "Optional schema format version (1 or 2).",
          },
        },
        additionalProperties: false,
      },
      annotations: {
        title: "Get Widget Schema",
        readOnlyHint: true,
        destructiveHint: false,
        openWorldHint: false,
      },
    },
    {
      name: "get_widget",
      title: "Get Existing Widget",
      description:
        "Load an existing widget spec and preview state/snapshot by its temporary import ID so you can edit it cleanly with update_widget.",
      inputSchema: {
        type: "object",
        properties: {
          id: {
            type: "string",
            description: "Temporary widget import ID (e.g. from the user's edit prompt).",
          },
        },
        required: ["id"],
        additionalProperties: false,
      },
      annotations: {
        title: "Get Existing Widget",
        readOnlyHint: true,
        destructiveHint: false,
        openWorldHint: false,
      },
    },
    {
      name: "create_widget",
      title: "Create Widget",
      description: isV2
        ? "Compile and validate a Widget Engine v2 WidgetSpec (format: 2), store it temporarily for 24 hours, and return a one-tap Universal Link (https://aiwidgetmaker.app/open/<id>) to open the widget in AI Widget Maker. Also returns edit_token for update_widget."
        : "Validate a declarative WidgetSpec JSON, store it temporarily for 24 hours, and return a one-tap Universal Link (https://aiwidgetmaker.app/open/<id>) to open the widget in the AI Widget Maker iOS app. Also returns an edit_token so you can iterate using update_widget. If validation fails, read the returned errors and retry.",
      inputSchema: {
        type: "object",
        properties: {
          title: {
            type: "string",
            description: "Optional widget title override (max 32 characters).",
          },
          spec_json: {
            type: "string",
            description: isV2
              ? 'JSON string of a format: 2 WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"state":<WidgetState>}.'
              : 'JSON string of either a WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}.',
          },
          initial_snapshot_json: {
            type: "string",
            description:
              'Optional JSON string of v1 WidgetSnapshot ({"strings":{},"numbers":{},"stringArrays":{},"numberArrays":{},"timestamps":{},"checklists":{}}).',
          },
          state_json: {
            type: "string",
            description:
              'Optional JSON string of v2 WidgetState ({"values":{...}}).',
          },
        },
        required: ["spec_json"],
        additionalProperties: false,
      },
      annotations: {
        title: "Create Widget",
        readOnlyHint: false,
        destructiveHint: false,
        openWorldHint: false,
      },
      _meta: PREVIEW_TOOL_META,
    },
    {
      name: "update_widget",
      title: "Update Widget",
      description:
        "Update an existing widget created by create_widget using its id and edit_token. Keeps the same Universal Link URL and extends expiration by 24 hours.",
      inputSchema: {
        type: "object",
        properties: {
          id: {
            type: "string",
            description: "Widget import ID returned by create_widget.",
          },
          edit_token: {
            type: "string",
            description: "Secret edit_token returned by create_widget.",
          },
          title: {
            type: "string",
            description: "Optional widget title override (max 32 characters).",
          },
          spec_json: {
            type: "string",
            description: isV2
              ? 'Updated JSON string of a format: 2 WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"state":<WidgetState>}.'
              : 'Updated JSON string of either a WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}.',
          },
          initial_snapshot_json: {
            type: "string",
            description: "Optional updated v1 WidgetSnapshot JSON string.",
          },
          state_json: {
            type: "string",
            description:
              'Optional updated JSON string of v2 WidgetState ({"values":{...}}).',
          },
        },
        required: ["id", "edit_token", "spec_json"],
        additionalProperties: false,
      },
      annotations: {
        title: "Update Widget",
        readOnlyHint: false,
        destructiveHint: true,
        openWorldHint: false,
      },
      _meta: PREVIEW_TOOL_META,
    },
  ];
}

function randomToken(bytesLen = 16): string {
  const bytes = new Uint8Array(bytesLen);
  crypto.getRandomValues(bytes);
  let binary = "";
  for (const b of bytes) binary += String.fromCharCode(b);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function mcpCorsHeaders(): Record<string, string> {
  return {
    "access-control-allow-origin": "*",
    "access-control-allow-methods": "GET, POST, OPTIONS",
    "access-control-allow-headers": "content-type, accept, mcp-session-id, mcp-protocol-version",
  };
}

function jsonRpcResult(id: unknown, result: unknown, status = 200): Response {
  return new Response(JSON.stringify({ jsonrpc: "2.0", id: id ?? null, result }), {
    status,
    headers: { "content-type": "application/json", ...mcpCorsHeaders() },
  });
}

function jsonRpcError(id: unknown, code: number, message: string, status = 200): Response {
  return new Response(JSON.stringify({ jsonrpc: "2.0", id: id ?? null, error: { code, message } }), {
    status,
    headers: { "content-type": "application/json", ...mcpCorsHeaders() },
  });
}

function toolResult(
  payload: unknown,
  isError = false,
  structuredOverride?: Record<string, unknown>
) {
  return {
    content: [{ type: "text", text: JSON.stringify(payload, null, 2) }],
    structuredContent: structuredOverride ?? (payload && typeof payload === "object" ? payload : undefined),
    isError,
  };
}

function buildMcpCapabilitiesForV2(specCandidate: Record<string, unknown>): {
  capabilities: Capabilities;
  prompt: string;
} {
  const sources = Array.isArray(specCandidate.sources)
    ? (specCandidate.sources as Array<Record<string, unknown>>)
    : [];
  const stateDecls = Array.isArray(specCandidate.state)
    ? (specCandidate.state as Array<Record<string, unknown>>)
    : [];

  const customMap = new Map<string, { id: string; kind: "rest"; name: string; fields: Record<string, { type: StateType }> }>();
  const promptHints: string[] = [];

  for (const src of sources) {
    const kind = typeof src?.kind === "string" ? src.kind : "";
    const id = typeof src?.id === "string" ? src.id : "";
    if (kind === "calendar") promptHints.push("calendar");
    if (kind === "reminders") promptHints.push("reminders");
    if (kind.startsWith("src_") && id) {
      const fields: Record<string, { type: StateType }> = {};
      for (const decl of stateDecls) {
        const from = decl?.from as { source?: string; field?: string } | undefined;
        const declType = decl?.type as StateType | undefined;
        if (from && from.source === id && typeof from.field === "string" && declType) {
          fields[from.field] = { type: declType };
        }
      }
      customMap.set(kind, {
        id: kind,
        kind: "rest",
        name: kind,
        fields,
      });
    }
  }

  return {
    capabilities: {
      platform: "ios",
      sources: {
        calendar: "notDetermined",
        reminders: "notDetermined",
        health: "unavailable",
        weather: "available",
      },
      custom: [...customMap.values()],
    },
    prompt: promptHints.length > 0 ? `widget with ${promptHints.join(" ")}` : String(specCandidate.title || "widget"),
  };
}

export function buildPreviewV2FromV1(
  specObj: Record<string, unknown>,
  snapObj: Record<string, unknown>
): { spec: Record<string, unknown>; state: Record<string, unknown> } | undefined {
  try {
    const converted = convertV1ToV2({ spec: specObj, initialSnapshot: snapObj });
    if (!converted?.spec || converted.spec.format !== 2) return undefined;
    return {
      spec: converted.spec as unknown as Record<string, unknown>,
      state: initialState(converted.spec) as unknown as Record<string, unknown>,
    };
  } catch {
    return undefined;
  }
}

function generateValidV2SpecId(): string {
  const raw = randomToken(6).toLowerCase().replace(/[^a-z0-9-]/g, "").slice(0, 12);
  return `w-mcp-${raw || "widget"}`;
}

function isV2ValueCompatible(decl: Record<string, unknown>, value: unknown): boolean {
  const t = decl.type;
  if (t === "number") return typeof value === "number" && Number.isFinite(value);
  if (t === "text") return typeof value === "string";
  if (t === "flag") return typeof value === "boolean";
  if (t === "choice") {
    return typeof value === "string" && Array.isArray(decl.options) && decl.options.includes(value);
  }
  if (t === "date") return value === null || typeof value === "string";
  if (t === "list") return Array.isArray(value) && value.every((x) => typeof x === "string");
  if (t === "series") return Array.isArray(value) && value.every((x) => typeof x === "number" && Number.isFinite(x));
  if (t === "checklist") {
    return (
      Array.isArray(value) &&
      value.every(
        (x) =>
          typeof x === "object" &&
          x !== null &&
          typeof (x as Record<string, unknown>).label === "string" &&
          typeof (x as Record<string, unknown>).done === "boolean"
      )
    );
  }
  return false;
}

function parseAndValidateImportInput(
  args: Record<string, unknown>,
  defaultFormat: 1 | 2,
  options?: { baseSpec?: Spec }
):
  | {
      ok: true;
      format: 1 | 2;
      title: string;
      specObj: Record<string, unknown>;
      snapshotObj: Record<string, unknown>;
      hasExplicitSnapshot: boolean;
      specJson: string;
      snapshotJson: string;
      warnings?: string[];
      previewV2?: { spec: Record<string, unknown>; state: Record<string, unknown> };
    }
  | { ok: false; errors: string[]; compileErrors?: unknown[] } {
  const rawSpecStr = typeof args.spec_json === "string" ? args.spec_json : "";
  if (!rawSpecStr.trim()) {
    return { ok: false, errors: ["spec_json must be a non-empty JSON string."] };
  }
  if (rawSpecStr.length > MAX_SPEC_BYTES) {
    return { ok: false, errors: [`spec_json exceeds ${MAX_SPEC_BYTES} bytes limit.`] };
  }

  let parsedRaw: unknown;
  try {
    parsedRaw = JSON.parse(rawSpecStr.trim().replace(/^```[a-zA-Z]*\s*/, "").replace(/\s*```$/, ""));
  } catch (err) {
    return { ok: false, errors: [`Invalid JSON in spec_json: ${String((err as Error).message || err)}`] };
  }
  if (!parsedRaw || typeof parsedRaw !== "object" || Array.isArray(parsedRaw)) {
    return { ok: false, errors: ["spec_json must decode to a JSON object."] };
  }

  const rawObj = parsedRaw as Record<string, unknown>;
  const hasEnvelope = Boolean(rawObj.spec && typeof rawObj.spec === "object" && !Array.isArray(rawObj.spec));
  const envelopeSpec = hasEnvelope ? (rawObj.spec as Record<string, unknown>) : rawObj;

  const isV2Input =
    envelopeSpec.format === 2 ||
    (defaultFormat === 2 &&
      envelopeSpec.schemaVersion !== 1 &&
      !("rootNode" in envelopeSpec) &&
      !("surfaceTheme" in envelopeSpec));

  let snapshotObj: Record<string, unknown> = {};
  let hasExplicitSnapshot = false;
  if (hasEnvelope) {
    if (rawObj.state && typeof rawObj.state === "object" && !Array.isArray(rawObj.state)) {
      snapshotObj = rawObj.state as Record<string, unknown>;
      hasExplicitSnapshot = true;
    } else if (rawObj.initialSnapshot && typeof rawObj.initialSnapshot === "object" && !Array.isArray(rawObj.initialSnapshot)) {
      snapshotObj = rawObj.initialSnapshot as Record<string, unknown>;
      hasExplicitSnapshot = true;
    }
  }
  const explicitStateStr =
    typeof args.state_json === "string" && args.state_json.trim()
      ? args.state_json.trim()
      : typeof args.initial_snapshot_json === "string" && args.initial_snapshot_json.trim()
      ? args.initial_snapshot_json.trim()
      : "";
  if (explicitStateStr) {
    if (explicitStateStr.length > MAX_SNAPSHOT_BYTES) {
      return { ok: false, errors: [`state/initial_snapshot_json exceeds ${MAX_SNAPSHOT_BYTES} bytes limit.`] };
    }
    try {
      const snapParsed = JSON.parse(explicitStateStr);
      if (!snapParsed || typeof snapParsed !== "object" || Array.isArray(snapParsed)) {
        return { ok: false, errors: ["state/initial_snapshot_json must decode to a JSON object."] };
      }
      snapshotObj = snapParsed as Record<string, unknown>;
      hasExplicitSnapshot = true;
    } catch (err) {
      return { ok: false, errors: [`Invalid JSON in state/initial_snapshot_json: ${String((err as Error).message || err)}`] };
    }
  }

  const workingSpec: Record<string, unknown> = { ...envelopeSpec };
  if (typeof args.title === "string" && args.title.trim()) {
    workingSpec.title = args.title.trim().slice(0, 32);
  }

  if (isV2Input) {
    workingSpec.format = 2;
    if (options?.baseSpec?.id && SPEC_ID_RE.test(options.baseSpec.id)) {
      if (typeof workingSpec.id !== "string" || !SPEC_ID_RE.test(workingSpec.id)) {
        workingSpec.id = options.baseSpec.id;
      }
    } else if (typeof workingSpec.id !== "string" || !SPEC_ID_RE.test(workingSpec.id)) {
      workingSpec.id = generateValidV2SpecId();
    }
    const { capabilities, prompt } = buildMcpCapabilitiesForV2(workingSpec);
    const resizeHint =
      options?.baseSpec && typeof workingSpec.family === "string" && workingSpec.family !== options.baseSpec.family
        ? ` resize ${workingSpec.family}`
        : "";
    const compiled = compile(workingSpec, {
      mode: options?.baseSpec ? "edit" : "build",
      prompt: `${prompt}${resizeHint}`,
      baseSpec: options?.baseSpec,
      capabilities,
    });
    if (!compiled.ok) {
      return {
        ok: false,
        errors: compiled.errors.map((e) => `[${e.code}] ${e.path}: ${e.message} (Hint: ${e.hint})`),
        compileErrors: compiled.errors,
      };
    }

    const reconciledValues: Record<string, unknown> = { ...compiled.state.values };
    const suppliedValues =
      snapshotObj.values && typeof snapshotObj.values === "object" && !Array.isArray(snapshotObj.values)
        ? (snapshotObj.values as Record<string, unknown>)
        : null;
    if (suppliedValues) {
      for (const decl of compiled.spec.state as Array<Record<string, unknown>>) {
        const key = String(decl.key);
        if (Object.prototype.hasOwnProperty.call(suppliedValues, key) && isV2ValueCompatible(decl, suppliedValues[key])) {
          reconciledValues[key] = suppliedValues[key];
        }
      }
    }
    const finalState = { values: reconciledValues, undo: [] as unknown[] };
    const specJson = JSON.stringify(compiled.spec);
    const snapshotJson = JSON.stringify(finalState);
    if (specJson.length > MAX_SPEC_BYTES) {
      return { ok: false, errors: [`Compiled spec exceeds ${MAX_SPEC_BYTES} bytes.`] };
    }
    if (snapshotJson.length > MAX_SNAPSHOT_BYTES) {
      return { ok: false, errors: [`State exceeds ${MAX_SNAPSHOT_BYTES} bytes.`] };
    }
    return {
      ok: true,
      format: 2,
      title: String(compiled.spec.title || "Custom Widget").slice(0, 32),
      specObj: compiled.spec as unknown as Record<string, unknown>,
      snapshotObj: finalState,
      hasExplicitSnapshot,
      specJson,
      snapshotJson,
      warnings: compiled.warnings.map((w) => w.message),
      previewV2: {
        spec: compiled.spec as unknown as Record<string, unknown>,
        state: finalState,
      },
    };
  }

  // v1 branch (preserved unchanged for live App Store v1.2 users)
  const normalizedEnvelopeStr = normalizeWidgetResponse(
    JSON.stringify({ spec: workingSpec, initialSnapshot: snapshotObj }),
    "edit",
    String(workingSpec.title || "")
  );
  let normalizedEnvelope: Record<string, unknown>;
  try {
    normalizedEnvelope = JSON.parse(normalizedEnvelopeStr) as Record<string, unknown>;
  } catch {
    return { ok: false, errors: ["Failed to normalize widget JSON."] };
  }

  const specObj = (normalizedEnvelope.spec || workingSpec) as Record<string, unknown>;
  const finalSnap = (normalizedEnvelope.initialSnapshot && typeof normalizedEnvelope.initialSnapshot === "object"
    ? normalizedEnvelope.initialSnapshot
    : snapshotObj) as Record<string, unknown>;

  const errors = validateWidgetSpecObject(specObj);
  if (errors.length > 0) {
    return { ok: false, errors };
  }

  const specJson = JSON.stringify(specObj);
  const snapshotJson = JSON.stringify(finalSnap);
  if (specJson.length > MAX_SPEC_BYTES) {
    return { ok: false, errors: [`Normalized spec exceeds ${MAX_SPEC_BYTES} bytes.`] };
  }
  if (snapshotJson.length > MAX_SNAPSHOT_BYTES) {
    return { ok: false, errors: [`Snapshot exceeds ${MAX_SNAPSHOT_BYTES} bytes.`] };
  }

  const previewV2 = buildPreviewV2FromV1(specObj, finalSnap);

  return {
    ok: true,
    format: 1,
    title: String(specObj.title || "Custom Widget").slice(0, 32),
    specObj,
    snapshotObj: finalSnap,
    hasExplicitSnapshot,
    specJson,
    snapshotJson,
    previewV2,
  };
}

export async function createTemporaryWidgetImport(
  env: Env,
  ctx: ExecutionContext | undefined,
  args: Record<string, unknown>
): Promise<
  | {
      ok: true;
      format: 1 | 2;
      id: string;
      title: string;
      edit_token: string;
      import_url: string;
      expires_at: string;
      specObj: Record<string, unknown>;
      snapshotObj: Record<string, unknown>;
      warnings?: string[];
      previewV2?: { spec: Record<string, unknown>; state: Record<string, unknown> };
    }
  | { ok: false; errors: string[]; compileErrors?: unknown[] }
> {
  const checked = parseAndValidateImportInput(args, resolveMcpDefaultFormat(env));
  if (!checked.ok) {
    return { ok: false, errors: checked.errors, compileErrors: checked.compileErrors };
  }
  const importId = randomToken(16);
  const editToken = randomToken(24);
  const editTokenHash = await sha256Hex(editToken);
  const expiresAt = new Date(Date.now() + IMPORT_TTL_HOURS * 3600 * 1000)
    .toISOString()
    .replace("T", " ")
    .slice(0, 19);

  await env.DB.prepare(
    `INSERT INTO widget_imports (id, edit_token_hash, envelope_type, title, spec_json, snapshot_json, expires_at)
     VALUES (?, ?, 'widget', ?, ?, ?, ?)`
  )
    .bind(importId, editTokenHash, checked.title, checked.specJson, checked.snapshotJson, expiresAt)
    .run();

  pruneExpiredImportsAsync(env, ctx);

  return {
    ok: true,
    format: checked.format,
    id: importId,
    title: checked.title,
    edit_token: editToken,
    import_url: `https://aiwidgetmaker.app/open/${importId}`,
    expires_at: expiresAt,
    specObj: checked.specObj,
    snapshotObj: checked.snapshotObj,
    warnings: checked.warnings,
    previewV2: checked.previewV2,
  };
}

function pruneExpiredImportsAsync(env: Env, ctx?: ExecutionContext): void {
  // Sample ~5% of writes instead of hitting D1 with DELETE on every create/update.
  if (Math.random() >= 0.05) return;
  const p = env.DB.prepare("DELETE FROM widget_imports WHERE expires_at < datetime('now')").run().catch(() => {});
  if (ctx?.waitUntil) ctx.waitUntil(p);
}

export async function handleMCP(
  req: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  const defaultFormat = resolveMcpDefaultFormat(env);
  const tools = buildMcpTools(defaultFormat);

  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: mcpCorsHeaders() });
  }
  if (req.method === "GET") {
    return new Response(
      JSON.stringify({
        name: MCP_SERVER_INFO.name,
        version: MCP_SERVER_INFO.version,
        protocol: "MCP Streamable HTTP",
        endpoint: "https://aiwidgetmaker.app/mcp",
        defaultFormat,
        tools: tools.map((t) => t.name),
      }),
      { status: 200, headers: { "content-type": "application/json", ...mcpCorsHeaders() } }
    );
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "content-type": "application/json", ...mcpCorsHeaders() },
    });
  }

  const rawBody = await req.text();
  if (rawBody.length > MAX_MCP_BODY_BYTES) {
    return jsonRpcError(null, -32600, "Request payload too large (max 40 KB).", 413);
  }

  let msg: Record<string, unknown>;
  try {
    msg = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    return jsonRpcError(null, -32700, "Parse error: invalid JSON.", 400);
  }

  const id = msg.id;
  const method = typeof msg.method === "string" ? msg.method : "";
  const params = (msg.params && typeof msg.params === "object" ? msg.params : {}) as Record<string, unknown>;
  const rpcTarget =
    typeof params.name === "string"
      ? params.name
      : typeof params.uri === "string"
      ? params.uri
      : "";
  console.log("mcp_rpc", method, rpcTarget);

  if (method === "notifications/initialized" || method === "notifications/cancelled") {
    return new Response(null, { status: 202, headers: mcpCorsHeaders() });
  }

  const mcpCapabilities = {
    tools: { listChanged: false },
    resources: { listChanged: false },
    extensions: {
      "io.modelcontextprotocol/ui": { mimeTypes: [PREVIEW_MIME_TYPE] },
    },
  };
  const mcpInstructions =
    "Use get_widget_schema first, then call create_widget with a valid WidgetSpec JSON string. Return the import_url to the user so they can tap it to open the widget in AI Widget Maker on iPhone. Save edit_token to refine the widget via update_widget.";

  if (method === "server/discover") {
    return jsonRpcResult(id, {
      supportedVersions: ["2026-07-28", "2025-11-25", "2025-03-26"],
      capabilities: mcpCapabilities,
      serverInfo: MCP_SERVER_INFO,
      instructions: mcpInstructions,
    });
  }

  if (method === "initialize") {
    const clientProtocol = typeof params.protocolVersion === "string" ? params.protocolVersion : "2025-03-26";
    return jsonRpcResult(id, {
      protocolVersion: clientProtocol,
      capabilities: mcpCapabilities,
      serverInfo: MCP_SERVER_INFO,
      instructions: mcpInstructions,
    });
  }

  if (method === "ping") {
    return jsonRpcResult(id, {});
  }

  if (method === "resources/list") {
    return jsonRpcResult(id, {
      resources: [
        {
          uri: PREVIEW_RESOURCE_URI,
          name: "AI Widget Maker Preview",
          description: "Interactive visual preview card rendered inside Claude and ChatGPT for created or updated widgets.",
          mimeType: PREVIEW_MIME_TYPE,
        },
      ],
    });
  }

  if (method === "resources/read") {
    const uri = typeof params.uri === "string" ? params.uri : "";
    if (uri !== PREVIEW_RESOURCE_URI) {
      return jsonRpcError(id, -32002, `Resource not found: ${uri}`);
    }
    return jsonRpcResult(id, {
      contents: [
        {
          uri: PREVIEW_RESOURCE_URI,
          mimeType: PREVIEW_MIME_TYPE,
          text: buildPreviewAppHTML(undefined, { standalone: false }),
          _meta: {
            ui: {
              prefersBorder: false,
              csp: { connectDomains: [], resourceDomains: [] },
            },
            "openai/widgetPrefersBorder": false,
            "openai/widgetCSP": { connect_domains: [], resource_domains: [] },
          },
        },
      ],
      ttlMs: 0,
      cacheScope: "private",
    });
  }

  if (method === "tools/list") {
    return jsonRpcResult(id, { tools });
  }

  if (method === "tools/call") {
    const toolName = typeof params.name === "string" ? params.name : "";
    const args = (params.arguments && typeof params.arguments === "object"
      ? params.arguments
      : {}) as Record<string, unknown>;

    if (toolName === "get_widget_schema") {
      const wantV2 = args.format === 2 || (args.format !== 1 && defaultFormat === 2);
      if (wantV2) {
        return jsonRpcResult(
          id,
          toolResult({
            format: 2,
            maxSpecBytes: MAX_SPEC_BYTES,
            themes: THEME_SWATCHES,
            fonts: FONTS_REGISTRY,
            icons: ICON_NAMES,
            sources: LIVE_IOS_SOURCE_MANIFESTS,
            catalog: buildSchemaCatalog(),
            rules: V2_MCP_RULES,
            jsonSchema: canonicalJsonSchema(),
            examples: GOLDEN_EXAMPLES_V2.map((e) => e.envelope.spec),
          })
        );
      }
      return jsonRpcResult(
        id,
        toolResult({
          ...buildCapabilityManifest(),
          maxSpecBytes: MAX_SPEC_BYTES,
          rules: SHARED_SPEC_RULES,
          examples: EXAMPLE_WIDGETS_V2,
        })
      );
    }

    if (toolName === "get_widget") {
      const importId = typeof args.id === "string" ? args.id.trim() : "";
      if (!importId || importId.length > 64 || !/^[A-Za-z0-9_-]+$/.test(importId)) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: ["Valid widget id is required."] }, true));
      }
      const row = await env.DB.prepare(
        "SELECT id, title, spec_json, snapshot_json, expires_at FROM widget_imports WHERE id = ?"
      )
        .bind(importId)
        .first<{ id: string; title: string; spec_json: string; snapshot_json: string; expires_at: string }>();
      if (!row || Date.parse(row.expires_at.replace(" ", "T") + "Z") < Date.now()) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: ["Widget import not found or expired."] }, true));
      }
      let specObj: Record<string, unknown> = {};
      let snapshotObj: Record<string, unknown> = {};
      try { specObj = JSON.parse(row.spec_json) as Record<string, unknown>; } catch {}
      try { snapshotObj = JSON.parse(row.snapshot_json || "{}") as Record<string, unknown>; } catch {}
      const payload: Record<string, unknown> = {
        ok: true,
        id: row.id,
        title: row.title,
        import_url: `https://aiwidgetmaker.app/open/${row.id}`,
        expires_at: row.expires_at,
        spec: specObj,
        initialSnapshot: snapshotObj,
      };
      if (specObj.format === 2) {
        payload.format = 2;
        payload.state = snapshotObj;
        try {
          const fit = checkLayoutFit(specObj as unknown as Spec);
          if (fit.warnings.length > 0) {
            payload.warnings = fit.warnings.map((w) => w.message);
          }
        } catch {}
      }
      return jsonRpcResult(id, toolResult(payload));
    }

    if (toolName === "create_widget") {
      const created = await createTemporaryWidgetImport(env, ctx, args);
      if (!created.ok) {
        return jsonRpcResult(
          id,
          toolResult(
            created.compileErrors
              ? { ok: false, errors: created.errors, compile_errors: created.compileErrors }
              : { ok: false, errors: created.errors },
            true
          )
        );
      }
      const summary: Record<string, unknown> = {
        ok: true,
        format: created.format,
        id: created.id,
        title: created.title,
        edit_token: created.edit_token,
        import_url: created.import_url,
        expires_at: created.expires_at,
        note: "Share import_url with the user so they can tap it on iPhone to import the widget into AI Widget Maker. Keep edit_token to refine it with update_widget.",
      };
      if (created.format === 1) {
        const designWarnings = checkDesignWarnings(created.specObj, created.snapshotObj);
        if (designWarnings.length > 0) {
          summary.design_warnings = designWarnings;
          summary.warning_hint = "Fix these layout/copy issues by calling update_widget once with the same id and edit_token before showing the final link.";
        }
      } else if (created.warnings && created.warnings.length > 0) {
        summary.warnings = created.warnings;
      }
      const structured: Record<string, unknown> = {
        ...summary,
        spec: created.specObj,
        initialSnapshot: created.snapshotObj,
      };
      if (created.format === 2) structured.state = created.snapshotObj;
      if (created.previewV2) structured.previewV2 = created.previewV2;
      return jsonRpcResult(id, {
        ...toolResult(summary, false, structured),
        _meta: PREVIEW_TOOL_META,
      });
    }

    if (toolName === "update_widget") {
      const importId = typeof args.id === "string" ? args.id.trim() : "";
      const editToken = typeof args.edit_token === "string" ? args.edit_token.trim() : "";
      if (!importId || !editToken) {
        return jsonRpcResult(
          id,
          toolResult({ ok: false, error_code: "missing_credentials", errors: ["id and edit_token are required."] }, true)
        );
      }

      const existing = await env.DB.prepare(
        "SELECT edit_token_hash, spec_json, snapshot_json FROM widget_imports WHERE id = ?"
      )
        .bind(importId)
        .first<{ edit_token_hash: string; spec_json: string; snapshot_json: string }>();

      if (!existing) {
        return jsonRpcResult(
          id,
          toolResult({ ok: false, error_code: "not_found", errors: ["Widget import not found or expired."] }, true)
        );
      }

      const suppliedHash = await sha256Hex(editToken);
      if (suppliedHash !== existing.edit_token_hash) {
        return jsonRpcResult(
          id,
          toolResult({ ok: false, error_code: "invalid_edit_token", errors: ["Invalid edit_token for this widget."] }, true)
        );
      }

      let existingBaseSpec: Spec | undefined;
      try {
        const parsedPrev = JSON.parse(existing.spec_json || "{}") as Record<string, unknown>;
        if (parsedPrev.format === 2) existingBaseSpec = parsedPrev as unknown as Spec;
      } catch {}

      const checked = parseAndValidateImportInput(args, defaultFormat, { baseSpec: existingBaseSpec });
      if (!checked.ok) {
        return jsonRpcResult(
          id,
          toolResult(
            checked.compileErrors
              ? { ok: false, error_code: "compile_failed", errors: checked.errors, compile_errors: checked.compileErrors }
              : { ok: false, error_code: "validation_failed", errors: checked.errors },
            true
          )
        );
      }

      let previewSnapshot: Record<string, unknown> = checked.snapshotObj;
      let finalSnapshotJson = checked.snapshotJson;
      if (!checked.hasExplicitSnapshot) {
        if (checked.format === 2) {
          let prevState: Record<string, unknown> | null = null;
          try {
            prevState = JSON.parse(existing.snapshot_json || "{}") as Record<string, unknown>;
          } catch {}
          const reconciled = reconcileState(
            checked.specObj as unknown as Spec,
            prevState as unknown as Parameters<typeof reconcileState>[1]
          );
          previewSnapshot = reconciled as unknown as Record<string, unknown>;
          finalSnapshotJson = JSON.stringify(reconciled);
        } else {
          finalSnapshotJson = existing.snapshot_json || "{}";
          try {
            previewSnapshot = JSON.parse(finalSnapshotJson) as Record<string, unknown>;
          } catch {}
        }
      }

      const expiresAt = new Date(Date.now() + IMPORT_TTL_HOURS * 3600 * 1000)
        .toISOString()
        .replace("T", " ")
        .slice(0, 19);

      await env.DB.prepare(
        `UPDATE widget_imports
         SET title = ?, spec_json = ?, snapshot_json = ?, expires_at = ?
         WHERE id = ?`
      )
        .bind(checked.title, checked.specJson, finalSnapshotJson, expiresAt, importId)
        .run();

      pruneExpiredImportsAsync(env, ctx);
      const updateSummary: Record<string, unknown> = {
        ok: true,
        format: checked.format,
        id: importId,
        title: checked.title,
        import_url: `https://aiwidgetmaker.app/open/${importId}`,
        expires_at: expiresAt,
      };
      if (checked.format === 1) {
        const updateWarnings = checkDesignWarnings(checked.specObj, previewSnapshot);
        if (updateWarnings.length > 0) {
          updateSummary.design_warnings = updateWarnings;
        }
      } else if (checked.warnings && checked.warnings.length > 0) {
        updateSummary.warnings = checked.warnings;
      }
      let previewV2 = checked.previewV2;
      if (checked.format === 2) {
        previewV2 = { spec: checked.specObj, state: previewSnapshot };
      } else if (!checked.hasExplicitSnapshot) {
        previewV2 = buildPreviewV2FromV1(checked.specObj, previewSnapshot);
      }
      const structured: Record<string, unknown> = {
        ...updateSummary,
        spec: checked.specObj,
        initialSnapshot: previewSnapshot,
      };
      if (checked.format === 2) structured.state = previewSnapshot;
      if (previewV2) structured.previewV2 = previewV2;
      return jsonRpcResult(id, {
        ...toolResult(updateSummary, false, structured),
        _meta: PREVIEW_TOOL_META,
      });
    }

    return jsonRpcError(id, -32602, `Unknown tool: ${toolName}`);
  }

  return jsonRpcError(id, -32601, `Method not found: ${method}`);
}
