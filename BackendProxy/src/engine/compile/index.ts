import { z } from "zod";
import { initialState } from "../runtime";
import { DesignBriefSchema, SpecSchema, type DesignBrief } from "../schema";
import { checkCapabilities } from "./capabilities";
import { cleanupSpecObject } from "./cleanup";
import { applyEditInvariants } from "./editInvariants";
import { checkExpressions } from "./expressions";
import { checkLayoutFit } from "./layoutFit";
import { parseRawInput } from "./parse";
import { buildSymbolTable, checkReferences } from "./references";
import type { CompileError, CompileOptions, CompileResult } from "./types";

export * from "./types";
export { extractBalancedJsonObject, parseRawInput } from "./parse";
export { cleanupSpecObject } from "./cleanup";
export { estimateLayoutHeight } from "./layoutFit";

function buildZodHint(issue: z.ZodIssue): string {
  const rec = issue as unknown as Record<string, unknown>;
  const code = String(rec.code ?? "");
  const pathStr = issue.path.join(".");
  if (code === "invalid_value" || code === "invalid_enum_value") {
    const values = Array.isArray(rec.values)
      ? rec.values
      : Array.isArray(rec.options)
        ? rec.options
        : null;
    if (values && values.length > 0) {
      const sample = values.slice(0, 10).join(", ");
      return `Use one of the allowed values: ${sample}${values.length > 10 ? "…" : ""}.`;
    }
  }
  if (code === "invalid_type") {
    const exp = rec.expected ? String(rec.expected) : "the required type";
    return `Provide a valid ${exp} at '${pathStr || "spec"}'.`;
  }
  if (code === "too_small") {
    const min = rec.minimum !== undefined ? String(rec.minimum) : "";
    return min
      ? `Value at '${pathStr}' is below minimum (${min}); increase its length or numeric value.`
      : `Increase the length or value at '${pathStr}'.`;
  }
  if (code === "too_big") {
    const max = rec.maximum !== undefined ? String(rec.maximum) : "";
    return max
      ? `Value at '${pathStr}' exceeds maximum (${max}); shorten or reduce it.`
      : `Shorten or reduce the value at '${pathStr}'.`;
  }
  if (code === "invalid_union" || code === "invalid_union_discriminator") {
    return `Check the 'type' discriminator and required fields at '${pathStr || "spec"}' against the schema catalog.`;
  }
  if (code === "invalid_format" || code === "invalid_string") {
    return `Ensure '${pathStr}' matches the required format (e.g. identifier key, #RRGGBB hex, or ISO date).`;
  }
  return `Update '${pathStr || "spec"}' so it matches the Widget Engine v2 schema.`;
}

function zodIssuesToErrors(err: z.ZodError): CompileError[] {
  return err.issues.map((issue) => ({
    path: issue.path.length > 0 ? issue.path.join(".") : "spec",
    code: "schema",
    message: issue.message,
    hint: buildZodHint(issue),
  }));
}

export function compile(raw: string | object, opts: CompileOptions): CompileResult {
  // 1. Parse JSON envelope or bare spec
  const parsed = parseRawInput(raw);
  if (!parsed.ok) {
    return {
      ok: false,
      errors: [
        {
          path: "root",
          code: "parse",
          message: parsed.message,
          hint: "Return a single valid JSON object containing {designBrief, notice, spec}.",
        },
      ],
    };
  }

  // 2. Lossless cleanup only
  const cleanedSpec = cleanupSpecObject(parsed.envelope.spec);

  // 3. Zod schema check
  const specCheck = SpecSchema.safeParse(cleanedSpec);
  if (!specCheck.success) {
    return { ok: false, errors: zodIssuesToErrors(specCheck.error) };
  }

  let spec = specCheck.data;
  let designBrief: DesignBrief | null = null;
  if (parsed.envelope.designBrief) {
    const dbCheck = DesignBriefSchema.safeParse(parsed.envelope.designBrief);
    if (dbCheck.success) designBrief = dbCheck.data;
  }

  // 4 & 5. Expressions (arity, types, depth, cycles) + symbol table + references
  const exprResult = checkExpressions(spec);
  const { symbols, errors: symErrors } = buildSymbolTable(spec, exprResult.derivedTypes);
  const refErrors = checkReferences(spec, symbols);

  // 6. Capabilities, live fields, dead controls, URLs, icon registry
  const capErrors = checkCapabilities(spec, opts.prompt, opts.capabilities);

  // 7. Layout fit & family rules
  const layoutResult = checkLayoutFit(spec);

  const allErrors = [
    ...exprResult.errors,
    ...symErrors,
    ...refErrors,
    ...capErrors,
    ...layoutResult.errors,
  ];

  if (allErrors.length > 0) {
    return { ok: false, errors: allErrors };
  }

  // 8. Edit invariants (deterministic id/family pinning with warnings)
  const invariantResult = applyEditInvariants(spec, opts.mode, opts.prompt, opts.baseSpec);
  spec = invariantResult.spec;

  // 9. Return compiled spec + initial typed state
  return {
    ok: true,
    spec,
    state: initialState(spec),
    notice: parsed.envelope.notice,
    designBrief,
    warnings: [...invariantResult.warnings, ...layoutResult.warnings],
  };
}
