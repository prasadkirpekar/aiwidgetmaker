// Stateless Streamable HTTP MCP server for ChatGPT & Claude.
// Public import API, /open landing page, AASA, and OpenAI challenge live in ./imports.ts.

import { sha256Hex } from "./auth";
import { SIZE_PROFILES, checkDesignWarnings } from "./designCheck";
import { normalizeWidgetResponse } from "./normalize";
import {
  PREVIEW_MIME_TYPE,
  PREVIEW_RESOURCE_URI,
  buildPreviewAppHTML,
} from "./preview";
import { EXAMPLE_WIDGETS_V1, SHARED_SPEC_RULES } from "./prompts";
import { THEME_SWATCHES } from "./themes";
import type { Env, ExecutionContext } from "./types";
import { validateWidgetSpecObject } from "./validate";

const IMPORT_TTL_HOURS = 24;
const MAX_SPEC_BYTES = 24_000;
const MAX_SNAPSHOT_BYTES = 16_000;
const MAX_MCP_BODY_BYTES = 40_000;
const MCP_SERVER_INFO = {
  name: "ai-widget-maker",
  version: "1.2.0",
};

const PREVIEW_TOOL_META = {
  ui: { resourceUri: PREVIEW_RESOURCE_URI },
  "openai/outputTemplate": PREVIEW_RESOURCE_URI,
};

const MCP_TOOLS = [
  {
    name: "get_widget_schema",
    title: "Get Widget Schema",
    description:
      "Return the declarative AI Widget Maker JSON schema, node types, actions, size budgets, curated themes, and 3 high-craft example widgets. Always call this before create_widget.",
    inputSchema: {
      type: "object",
      properties: {},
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
      "Load an existing widget spec and preview snapshot by its temporary import ID so you can edit it cleanly with update_widget.",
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
    description:
      "Validate a declarative WidgetSpec JSON, store it temporarily for 24 hours, and return a one-tap Universal Link (https://aiwidgetmaker.app/open/<id>) to open the widget in the AI Widget Maker iOS app. Also returns an edit_token so you can iterate using update_widget. If validation fails, read the returned errors and retry.",
    inputSchema: {
      type: "object",
      properties: {
        title: {
          type: "string",
          description: "Optional widget title override (max 32 characters).",
        },
        spec_json: {
          type: "string",
          description:
            'JSON string of either a WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}.',
        },
        initial_snapshot_json: {
          type: "string",
          description:
            'Optional JSON string of WidgetSnapshot ({"strings":{},"numbers":{},"stringArrays":{},"numberArrays":{},"timestamps":{},"checklists":{}}).',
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
          description:
            'Updated JSON string of either a WidgetSpec object OR an envelope {"spec":<WidgetSpec>,"initialSnapshot":<WidgetSnapshot>}.',
        },
        initial_snapshot_json: {
          type: "string",
          description: "Optional updated WidgetSnapshot JSON string.",
        },
      },
      required: ["id", "edit_token", "spec_json"],
      additionalProperties: false,
    },
    annotations: {
      title: "Update Widget",
      readOnlyHint: false,
      destructiveHint: false,
      openWorldHint: false,
    },
    _meta: PREVIEW_TOOL_META,
  },
];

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

function parseAndValidateImportInput(args: Record<string, unknown>):
  | { ok: true; title: string; specObj: Record<string, unknown>; snapshotObj: Record<string, unknown>; hasExplicitSnapshot: boolean; specJson: string; snapshotJson: string }
  | { ok: false; errors: string[] } {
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

  let snapshotObj: Record<string, unknown> = {};
  let hasExplicitSnapshot = false;
  if (hasEnvelope && rawObj.initialSnapshot && typeof rawObj.initialSnapshot === "object" && !Array.isArray(rawObj.initialSnapshot)) {
    snapshotObj = rawObj.initialSnapshot as Record<string, unknown>;
    hasExplicitSnapshot = true;
  }
  if (typeof args.initial_snapshot_json === "string" && args.initial_snapshot_json.trim()) {
    if (args.initial_snapshot_json.length > MAX_SNAPSHOT_BYTES) {
      return { ok: false, errors: [`initial_snapshot_json exceeds ${MAX_SNAPSHOT_BYTES} bytes limit.`] };
    }
    try {
      const snapParsed = JSON.parse(args.initial_snapshot_json.trim());
      if (!snapParsed || typeof snapParsed !== "object" || Array.isArray(snapParsed)) {
        return { ok: false, errors: ["initial_snapshot_json must decode to a JSON object."] };
      }
      snapshotObj = snapParsed as Record<string, unknown>;
      hasExplicitSnapshot = true;
    } catch (err) {
      return { ok: false, errors: [`Invalid JSON in initial_snapshot_json: ${String((err as Error).message || err)}`] };
    }
  }

  const workingSpec: Record<string, unknown> = { ...envelopeSpec };
  if (typeof args.title === "string" && args.title.trim()) {
    workingSpec.title = args.title.trim().slice(0, 32);
  }
  if (workingSpec.schemaVersion === undefined) {
    workingSpec.schemaVersion = 1;
  }

  // Run existing normalizer to fix minor quirks (openURL https://, cadence aliases, etc.)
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

  return {
    ok: true,
    title: String(specObj.title || "Custom Widget").slice(0, 32),
    specObj,
    snapshotObj: finalSnap,
    hasExplicitSnapshot,
    specJson,
    snapshotJson,
  };
}

export async function createTemporaryWidgetImport(
  env: Env,
  ctx: ExecutionContext | undefined,
  args: Record<string, unknown>
): Promise<
  | {
      ok: true;
      id: string;
      title: string;
      edit_token: string;
      import_url: string;
      expires_at: string;
      specObj: Record<string, unknown>;
      snapshotObj: Record<string, unknown>;
    }
  | { ok: false; errors: string[] }
> {
  const checked = parseAndValidateImportInput(args);
  if (!checked.ok) {
    return { ok: false, errors: checked.errors };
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
    id: importId,
    title: checked.title,
    edit_token: editToken,
    import_url: `https://aiwidgetmaker.app/open/${importId}`,
    expires_at: expiresAt,
    specObj: checked.specObj,
    snapshotObj: checked.snapshotObj,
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
        tools: MCP_TOOLS.map((t) => t.name),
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
    return jsonRpcResult(id, { tools: MCP_TOOLS });
  }

  if (method === "tools/call") {
    const toolName = typeof params.name === "string" ? params.name : "";
    const args = (params.arguments && typeof params.arguments === "object"
      ? params.arguments
      : {}) as Record<string, unknown>;

    if (toolName === "get_widget_schema") {
      return jsonRpcResult(
        id,
        toolResult({
          schemaVersion: 1,
          limits: { maxDepth: 6, maxNodes: 40, minFontPoints: 11, titleMaxChars: 32, maxSpecBytes: MAX_SPEC_BYTES },
          sizeProfiles: SIZE_PROFILES,
          themes: Object.keys(THEME_SWATCHES),
          rules: SHARED_SPEC_RULES,
          examples: EXAMPLE_WIDGETS_V1,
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
      return jsonRpcResult(
        id,
        toolResult({
          ok: true,
          id: row.id,
          title: row.title,
          import_url: `https://aiwidgetmaker.app/open/${row.id}`,
          expires_at: row.expires_at,
          spec: specObj,
          initialSnapshot: snapshotObj,
        })
      );
    }

    if (toolName === "create_widget") {
      const created = await createTemporaryWidgetImport(env, ctx, args);
      if (!created.ok) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: created.errors }, true));
      }
      const designWarnings = checkDesignWarnings(created.specObj, created.snapshotObj);
      const summary: Record<string, unknown> = {
        ok: true,
        id: created.id,
        title: created.title,
        edit_token: created.edit_token,
        import_url: created.import_url,
        expires_at: created.expires_at,
        note: "Share import_url with the user so they can tap it on iPhone to import the widget into AI Widget Maker. Keep edit_token to refine it with update_widget.",
      };
      if (designWarnings.length > 0) {
        summary.design_warnings = designWarnings;
        summary.warning_hint = "Fix these layout/copy issues by calling update_widget once with the same id and edit_token before showing the final link.";
      }
      return jsonRpcResult(id, {
        ...toolResult(summary, false, {
          ...summary,
          spec: created.specObj,
          initialSnapshot: created.snapshotObj,
        }),
        _meta: PREVIEW_TOOL_META,
      });
    }

    if (toolName === "update_widget") {
      const importId = typeof args.id === "string" ? args.id.trim() : "";
      const editToken = typeof args.edit_token === "string" ? args.edit_token.trim() : "";
      if (!importId || !editToken) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: ["id and edit_token are required."] }, true));
      }

      const existing = await env.DB.prepare(
        "SELECT edit_token_hash, snapshot_json FROM widget_imports WHERE id = ?"
      )
        .bind(importId)
        .first<{ edit_token_hash: string; snapshot_json: string }>();

      if (!existing) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: ["Widget import not found or expired."] }, true));
      }

      const suppliedHash = await sha256Hex(editToken);
      if (suppliedHash !== existing.edit_token_hash) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: ["Invalid edit_token for this widget."] }, true));
      }

      const checked = parseAndValidateImportInput(args);
      if (!checked.ok) {
        return jsonRpcResult(id, toolResult({ ok: false, errors: checked.errors }, true));
      }

      const finalSnapshotJson = checked.hasExplicitSnapshot ? checked.snapshotJson : (existing.snapshot_json || "{}");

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

      let previewSnapshot: Record<string, unknown> = checked.snapshotObj;
      if (!checked.hasExplicitSnapshot) {
        try { previewSnapshot = JSON.parse(existing.snapshot_json || "{}") as Record<string, unknown>; } catch {}
      }
      const updateWarnings = checkDesignWarnings(checked.specObj, previewSnapshot);
      const updateSummary: Record<string, unknown> = {
        ok: true,
        id: importId,
        title: checked.title,
        import_url: `https://aiwidgetmaker.app/open/${importId}`,
        expires_at: expiresAt,
      };
      if (updateWarnings.length > 0) {
        updateSummary.design_warnings = updateWarnings;
      }
      return jsonRpcResult(id, {
        ...toolResult(updateSummary, false, {
          ...updateSummary,
          spec: checked.specObj,
          initialSnapshot: previewSnapshot,
        }),
        _meta: PREVIEW_TOOL_META,
      });
    }

    return jsonRpcError(id, -32602, `Unknown tool: ${toolName}`);
  }

  return jsonRpcError(id, -32601, `Method not found: ${method}`);
}
