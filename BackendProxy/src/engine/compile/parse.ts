export type ParsedEnvelope = {
  spec: Record<string, unknown>;
  designBrief: unknown;
  notice: string | null;
};

function stripCodeFences(raw: string): string {
  const trimmed = raw.trim();
  const fenceMatch = trimmed.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fenceMatch && fenceMatch[1]) {
    return fenceMatch[1].trim();
  }
  return trimmed;
}

export function extractBalancedJsonObject(raw: string): string | null {
  const text = stripCodeFences(raw);
  const start = text.indexOf("{");
  if (start === -1) return null;

  let depth = 0;
  let inString = false;
  let escaped = false;

  for (let i = start; i < text.length; i++) {
    const ch = text[i];
    if (escaped) {
      escaped = false;
      continue;
    }
    if (ch === "\\" && inString) {
      escaped = true;
      continue;
    }
    if (ch === '"') {
      inString = !inString;
      continue;
    }
    if (inString) continue;
    if (ch === "{") depth++;
    else if (ch === "}") {
      depth--;
      if (depth === 0) return text.slice(start, i + 1);
    }
  }
  return null;
}

export function parseRawInput(
  raw: string | object
): { ok: true; envelope: ParsedEnvelope } | { ok: false; message: string } {
  let obj: unknown;
  if (typeof raw === "string") {
    const jsonSlice = extractBalancedJsonObject(raw);
    if (!jsonSlice) {
      return { ok: false, message: "No balanced JSON object found in model output." };
    }
    try {
      obj = JSON.parse(jsonSlice);
    } catch (e) {
      return { ok: false, message: `Invalid JSON: ${(e as Error).message}` };
    }
  } else if (raw && typeof raw === "object" && !Array.isArray(raw)) {
    // Deep clone so cleanup never mutates caller objects.
    obj = structuredClone(raw);
  } else {
    return { ok: false, message: "Input must be a JSON string or object." };
  }

  if (!obj || typeof obj !== "object" || Array.isArray(obj)) {
    return { ok: false, message: "Root JSON value must be an object." };
  }

  const record = obj as Record<string, unknown>;
  if (record.spec && typeof record.spec === "object" && !Array.isArray(record.spec)) {
    const notice = typeof record.notice === "string" && record.notice.trim().length > 0
      ? record.notice.trim()
      : null;
    return {
      ok: true,
      envelope: {
        spec: record.spec as Record<string, unknown>,
        designBrief: record.designBrief ?? null,
        notice,
      },
    };
  }

  if (record.format !== undefined) {
    return {
      ok: true,
      envelope: {
        spec: record,
        designBrief: null,
        notice: null,
      },
    };
  }

  return {
    ok: false,
    message: "JSON object must contain either 'spec' (envelope) or 'format: 2' (spec).",
  };
}
