import { z } from "zod";
import { runHostedV2Model } from "../engine/providers";
import { KEY_PATTERN, type StateType } from "../engine/schema";
import { resolveAIConfig, resolveRemoteConfig, type Env } from "../types";

export const MAX_INFER_SAMPLE_BYTES = 8_192;
export const MAX_INFER_PER_HOUR = 30;
const MAX_INFERRED_FIELDS = 16;

const SENSITIVE_KEY_RE = /(token|secret|password|authorization|api_?key|consumer_?key|cookie)/i;
const MUTATING_TOOL_RE = /^(create|update|delete|remove|post|put|patch|send|trigger|set|toggle|run|execute|write)_/i;
const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:\d{2})?)?$/;

export const InferToolDescriptorSchema = z.object({
  name: z.string().min(1).max(64),
  description: z.string().max(240).optional(),
  isWrite: z.boolean().optional(),
});

export const InferSourceRequestSchema = z.object({
  kind: z.enum(["rest", "rss", "mcp"]),
  name: z.string().max(64).optional(),
  sample: z.string().optional(),
  readOnly: z.boolean().optional(),
  tools: z.array(InferToolDescriptorSchema).max(40).optional(),
  useAI: z.boolean().optional(),
});

export type InferSourceRequest = z.infer<typeof InferSourceRequestSchema>;

export type InferredField = {
  name: string;
  type: StateType;
  path: string;
  tool?: string;
  samplePreview?: string;
};

export type InferredWrite = {
  name: string;
  description: string;
};

export type InferSourceResponse = {
  ok: true;
  suggestedName?: string;
  fields: InferredField[];
  writes: InferredWrite[];
};

function utf8ByteLength(text: string): number {
  return new TextEncoder().encode(text).length;
}

export function sanitizeFieldKeyName(raw: string, fallbackIndex = 1): string {
  // Strip namespace prefixes like "odpt:delay" -> "delay", "train_delay" -> "trainDelay"
  const afterColon = raw.includes(":") ? raw.split(":").pop() ?? raw : raw;
  const parts = afterColon
    .replace(/[^a-zA-Z0-9_]+/g, " ")
    .trim()
    .split(/\s+/)
    .filter(Boolean);

  let joined = "";
  if (parts.length === 0) {
    joined = `field${fallbackIndex}`;
  } else {
    joined = parts
      .map((p, i) => {
        const clean = p.replace(/^_+|_+$/g, "");
        if (!clean) return "";
        if (i === 0) return clean.charAt(0).toLowerCase() + clean.slice(1);
        return clean.charAt(0).toUpperCase() + clean.slice(1);
      })
      .join("");
  }

  joined = joined.replace(/[^a-zA-Z0-9_]/g, "");
  if (!joined || !/^[a-zA-Z]/.test(joined)) {
    joined = `f_${joined || fallbackIndex}`;
  }
  if (joined.length > 32) {
    joined = joined.slice(0, 32);
  }
  return KEY_PATTERN.test(joined) ? joined : `field${fallbackIndex}`;
}

function dedupeKeyName(candidate: string, used: Set<string>): string {
  const base = candidate.slice(0, 32);
  if (!used.has(base)) {
    used.add(base);
    return base;
  }
  for (let i = 2; i < 99; i++) {
    const suffix = String(i);
    const next = `${base.slice(0, 32 - suffix.length)}${suffix}`;
    if (!used.has(next)) {
      used.add(next);
      return next;
    }
  }
  return `f_${used.size + 1}`;
}

function formatKeySegment(key: string): string {
  if (/^[a-zA-Z_][a-zA-Z0-9_]*$/.test(key)) {
    return `.${key}`;
  }
  const escaped = key.replace(/\\/g, "\\\\").replace(/'/g, "\\'");
  return `['${escaped}']`;
}

function unwrapMcpJson(sample: string): unknown | undefined {
  const trimmed = sample.trim();
  if (!trimmed) return undefined;
  let parsed: unknown;
  try {
    parsed = JSON.parse(trimmed);
  } catch {
    return undefined;
  }
  if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
    const rec = parsed as Record<string, unknown>;
    const result = rec.result as { content?: Array<{ text?: string }> } | undefined;
    if (result && Array.isArray(result.content)) {
      const text = result.content.map((c) => (typeof c?.text === "string" ? c.text : "")).join("\n").trim();
      if (text) {
        try {
          return JSON.parse(text);
        } catch {
          return { text };
        }
      }
    }
  }
  return parsed;
}

function previewString(value: unknown): string | undefined {
  if (value === null || value === undefined) return undefined;
  if (typeof value === "boolean") return value ? "true" : "false";
  if (typeof value === "number") return String(value);
  if (typeof value === "string") {
    const trimmed = value.trim();
    return trimmed.length > 48 ? `${trimmed.slice(0, 48)}…` : trimmed;
  }
  if (Array.isArray(value)) {
    const head = value.slice(0, 3).map((v) => (typeof v === "string" ? v.slice(0, 16) : String(v))).join(", ");
    return head ? `[${head}]` : "[]";
  }
  return undefined;
}

function collectJsonFields(
  value: unknown,
  path: string,
  lastKey: string,
  depth: number,
  toolName: string | undefined,
  usedNames: Set<string>,
  out: InferredField[]
): void {
  if (out.length >= MAX_INFERRED_FIELDS || depth > 5 || value === null || value === undefined) return;

  if (typeof value === "boolean") {
    out.push({
      name: dedupeKeyName(sanitizeFieldKeyName(lastKey || "flag", out.length + 1), usedNames),
      type: "flag",
      path,
      ...(toolName ? { tool: toolName } : {}),
      samplePreview: previewString(value),
    });
    return;
  }

  if (typeof value === "number" && Number.isFinite(value)) {
    out.push({
      name: dedupeKeyName(sanitizeFieldKeyName(lastKey || "value", out.length + 1), usedNames),
      type: "number",
      path,
      ...(toolName ? { tool: toolName } : {}),
      samplePreview: previewString(value),
    });
    return;
  }

  if (typeof value === "string") {
    const type: StateType = ISO_DATE_RE.test(value.trim()) ? "date" : "text";
    out.push({
      name: dedupeKeyName(sanitizeFieldKeyName(lastKey || "text", out.length + 1), usedNames),
      type,
      path,
      ...(toolName ? { tool: toolName } : {}),
      samplePreview: previewString(value),
    });
    return;
  }

  if (Array.isArray(value)) {
    if (value.length === 0) return;
    const allNums = value.every((x) => typeof x === "number" && Number.isFinite(x));
    if (allNums) {
      out.push({
        name: dedupeKeyName(sanitizeFieldKeyName(lastKey || "values", out.length + 1), usedNames),
        type: "series",
        path,
        ...(toolName ? { tool: toolName } : {}),
        samplePreview: previewString(value),
      });
      return;
    }
    const allStrings = value.every((x) => typeof x === "string");
    if (allStrings) {
      out.push({
        name: dedupeKeyName(sanitizeFieldKeyName(lastKey || "items", out.length + 1), usedNames),
        type: "list",
        path,
        ...(toolName ? { tool: toolName } : {}),
        samplePreview: previewString(value),
      });
      return;
    }
    const first = value[0];
    if (first && typeof first === "object" && !Array.isArray(first)) {
      collectJsonFields(first, `${path}[0]`, lastKey, depth + 1, toolName, usedNames, out);
    }
    return;
  }

  if (typeof value === "object") {
    const rec = value as Record<string, unknown>;
    const keys = Object.keys(rec).slice(0, 20);
    for (const k of keys) {
      if (out.length >= MAX_INFERRED_FIELDS) break;
      if (SENSITIVE_KEY_RE.test(k)) continue;
      const childPath = path === "$" ? `$${formatKeySegment(k)}` : `${path}${formatKeySegment(k)}`;
      collectJsonFields(rec[k], childPath, k, depth + 1, toolName, usedNames, out);
    }
  }
}

function inferRssFields(sample: string): InferredField[] {
  const titleMatch = sample.match(/<title[^>]*>(?:<!\[CDATA\[)?([^<\]]{1,60})/i);
  const sampleTitle = titleMatch ? titleMatch[1].trim() : undefined;
  return [
    { name: "feedTitle", type: "text", path: "feedTitle", ...(sampleTitle ? { samplePreview: sampleTitle } : {}) },
    { name: "latestTitle", type: "text", path: "latestTitle" },
    { name: "latestDate", type: "text", path: "latestDate" },
    { name: "latestLink", type: "text", path: "latestLink" },
    { name: "latestImage", type: "text", path: "latestImage" },
    { name: "titles", type: "list", path: "titles" },
    { name: "count", type: "number", path: "count" },
  ];
}

export function inferFieldsDeterministic(input: InferSourceRequest): {
  fields: InferredField[];
  writes: InferredWrite[];
} {
  const readOnly = input.readOnly !== false;
  const sample = (input.sample ?? "").trim();
  const usedNames = new Set<string>();
  const fields: InferredField[] = [];
  const writes: InferredWrite[] = [];

  if (input.kind === "rss") {
    return { fields: inferRssFields(sample), writes: [] };
  }

  if (input.kind === "mcp") {
    const tools = input.tools ?? [];
    const readTools = tools.filter((t) => !t.isWrite && !MUTATING_TOOL_RE.test(t.name));
    const writeTools = tools.filter((t) => Boolean(t.isWrite) || MUTATING_TOOL_RE.test(t.name));

    const primaryReadTool = readTools[0]?.name;
    if (sample) {
      const json = unwrapMcpJson(sample);
      if (json !== undefined) {
        collectJsonFields(json, "$", "", 0, primaryReadTool, usedNames, fields);
      }
    }

    if (fields.length === 0) {
      for (const tool of readTools.slice(0, MAX_INFERRED_FIELDS)) {
        fields.push({
          name: dedupeKeyName(sanitizeFieldKeyName(tool.name, fields.length + 1), usedNames),
          type: "text",
          path: "$",
          tool: tool.name,
          ...(tool.description ? { samplePreview: tool.description.slice(0, 48) } : {}),
        });
      }
    }

    if (!readOnly) {
      for (const wt of writeTools.slice(0, 8)) {
        writes.push({
          name: wt.name,
          description: (wt.description || `Run ${wt.name}`).slice(0, 200),
        });
      }
    }
    return { fields, writes };
  }

  // REST / JSON
  if (sample) {
    const json = unwrapMcpJson(sample);
    if (json !== undefined) {
      collectJsonFields(json, "$", "", 0, undefined, usedNames, fields);
    }
  }
  return { fields, writes };
}

const AIRenameResponseSchema = {
  type: "object",
  additionalProperties: false,
  required: ["suggestedName", "renames"],
  properties: {
    suggestedName: { type: "string" },
    renames: {
      type: "array",
      items: {
        type: "object",
        additionalProperties: false,
        required: ["path", "name"],
        properties: {
          path: { type: "string" },
          name: { type: "string" },
        },
      },
    },
  },
};

export async function inferSourceSchema(
  input: InferSourceRequest,
  env: Env,
  options?: {
    runAI?: (args: { systemPrompt: string; userPrompt: string }) => Promise<{ content: string }>;
  }
): Promise<InferSourceResponse> {
  if (input.sample && utf8ByteLength(input.sample) > MAX_INFER_SAMPLE_BYTES) {
    throw new Error("SAMPLE_TOO_LARGE");
  }

  const deterministic = inferFieldsDeterministic(input);
  let suggestedName = input.name?.trim() || undefined;
  let fields = deterministic.fields;

  const canUseAI =
    input.useAI !== false &&
    resolveRemoteConfig(env).features.sourceInferAIEnabled &&
    fields.length > 0 &&
    input.kind !== "rss" &&
    (Boolean(options?.runAI) || Boolean(env.AI));
  if (canUseAI) {
    try {
      const systemPrompt =
        "You rename JSON API field paths into short, clear camelCase identifiers matching ^[a-zA-Z][a-zA-Z0-9_]{0,31}$. " +
        "ONLY rename paths provided in the input list. Never invent paths.";
      const userPrompt = JSON.stringify({
        kind: input.kind,
        currentName: input.name || "",
        fields: fields.map((f) => ({ path: f.path, currentName: f.name, type: f.type, preview: f.samplePreview ?? "" })),
      });

      const aiResp = options?.runAI
        ? await options.runAI({ systemPrompt, userPrompt })
        : await runHostedV2Model(env, {
            model: resolveAIConfig(env).fastEdit,
            affinityKey: "aiwm-v2-source-infer",
            systemPrompt,
            userPrompt,
            jsonSchema: AIRenameResponseSchema,
          });

      const cleaned = aiResp.content
        .trim()
        .replace(/^```(?:json)?\s*/i, "")
        .replace(/\s*```$/, "");
      const parsed = JSON.parse(cleaned) as {
        suggestedName?: string;
        renames?: Array<{ path?: string; name?: string }>;
      };

      if (typeof parsed.suggestedName === "string" && parsed.suggestedName.trim().length > 0) {
        suggestedName = parsed.suggestedName.trim().slice(0, 64);
      }

      if (Array.isArray(parsed.renames)) {
        const validPaths = new Set(fields.map((f) => f.path));
        const renameMap = new Map<string, string>();
        for (const r of parsed.renames) {
          if (typeof r?.path === "string" && validPaths.has(r.path) && typeof r?.name === "string") {
            const clean = r.name.trim();
            if (KEY_PATTERN.test(clean)) {
              renameMap.set(r.path, clean);
            }
          }
        }
        const used = new Set<string>();
        fields = fields.map((f) => {
          const desired = renameMap.get(f.path) ?? f.name;
          return { ...f, name: dedupeKeyName(desired, used) };
        });
      }
    } catch {
      // Transparent fallback to deterministic naming on AI failure / timeout / Gateway 429 cap.
    }
  }

  return {
    ok: true,
    ...(suggestedName ? { suggestedName } : {}),
    fields,
    writes: deterministic.writes,
  };
}
