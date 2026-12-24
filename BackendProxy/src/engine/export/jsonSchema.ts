import { z } from "zod";
import { ModelEnvelopeSchema, SpecSchema } from "../schema";

type JsonObj = Record<string, unknown>;

function isPlainObject(v: unknown): v is JsonObj {
  return Boolean(v && typeof v === "object" && !Array.isArray(v));
}

function makeNullable(schema: unknown): unknown {
  if (!isPlainObject(schema)) return schema;
  // Already nullable via anyOf
  if (Array.isArray(schema.anyOf) && schema.anyOf.some((s) => isPlainObject(s) && s.type === "null")) {
    return schema;
  }
  if (schema.type === "null") return schema;
  return { anyOf: [schema, { type: "null" }] };
}

/**
 * Recursively transforms a JSON Schema into OpenAI Structured Outputs strict mode:
 * - Every object with `properties` gets `additionalProperties: false`
 * - Every property is listed in `required`
 * - Originally optional properties become `anyOf: [T, { type: "null" }]`
 * - Removes unsupported strict-mode keywords (`default`, `propertyNames`, etc.)
 * - Preserves `$defs` / `$ref` recursion
 */
function strictify(node: unknown, root: JsonObj): unknown {
  if (Array.isArray(node)) {
    return node.map((item) => strictify(item, root));
  }
  if (!isPlainObject(node)) return node;

  const out: JsonObj = {};
  for (const [k, v] of Object.entries(node)) {
    // Strip description in strict model payload to slash per-call schema tokens (~3x);
    // canonicalJsonSchema() keeps descriptions for human/MCP docs.
    if (k === "default" || k === "$schema" || k === "description") continue;
    if (k === "$defs" && isPlainObject(v)) {
      const defs: JsonObj = {};
      for (const [dk, dv] of Object.entries(v)) {
        defs[dk] = strictify(dv, root);
      }
      out.$defs = defs;
      continue;
    }
    if (k === "properties" && isPlainObject(v)) continue;
    if (k === "required") continue;
    if (k === "additionalProperties") continue;
    out[k] = strictify(v, root);
  }

  if (isPlainObject(node.properties)) {
    const origRequired = new Set<string>(
      Array.isArray(node.required) ? (node.required as string[]) : []
    );
    const props: JsonObj = {};
    const required: string[] = [];
    for (const [pk, pv] of Object.entries(node.properties)) {
      const strictProp = strictify(pv, root);
      props[pk] = origRequired.has(pk) ? strictProp : makeNullable(strictProp);
      required.push(pk);
    }
    out.properties = props;
    out.required = required;
    out.additionalProperties = false;
  } else if (out.type === "object" && !out.$ref) {
    out.additionalProperties = false;
  }

  // OpenAI strict mode forbids sibling keywords alongside $ref (e.g. description).
  if (typeof out.$ref === "string") {
    return { $ref: out.$ref };
  }

  // Collapse single-branch oneOf into anyOf for maximum provider compatibility.
  if (Array.isArray(out.oneOf)) {
    out.anyOf = out.oneOf;
    delete out.oneOf;
  }

  return out;
}

/**
 * Builds an acyclic layered schema by creating numbered `$defs` copies
 * (`<name>_d1`..`<name>_dN`) for recursive definitions instead of inlining
 * exponentially. Leaves at depth `maxDepth` keep only non-recursive branches.
 * Size grows linearly (O(depth)) instead of exponentially (O(k^depth)).
 */
function unrollAcyclicDefs(recursiveSchema: JsonObj, maxDepth: number): JsonObj {
  const srcDefs = isPlainObject(recursiveSchema.$defs) ? (recursiveSchema.$defs as JsonObj) : {};

  // Detect which defs are part of a reference cycle.
  const refsOf = (node: unknown, out = new Set<string>()): Set<string> => {
    if (Array.isArray(node)) {
      for (const item of node) refsOf(item, out);
    } else if (isPlainObject(node)) {
      if (typeof node.$ref === "string") {
        const m = node.$ref.match(/^#\/\$defs\/(.+)$/);
        if (m) out.add(m[1]);
      }
      for (const v of Object.values(node)) refsOf(v, out);
    }
    return out;
  };

  const adj = new Map<string, Set<string>>();
  for (const [k, v] of Object.entries(srcDefs)) adj.set(k, refsOf(v));

  const cyclic = new Set<string>();
  const reaches = (start: string, target: string, seen = new Set<string>()): boolean => {
    for (const nxt of adj.get(start) ?? []) {
      if (nxt === target) return true;
      if (!seen.has(nxt)) {
        seen.add(nxt);
        if (reaches(nxt, target, seen)) return true;
      }
    }
    return false;
  };
  for (const k of Object.keys(srcDefs)) {
    if (reaches(k, k)) cyclic.add(k);
  }

  // Rewrite refs inside a schema fragment at layer `depth`.
  const rewriteRefs = (node: unknown, depth: number): unknown => {
    if (Array.isArray(node)) return node.map((x) => rewriteRefs(x, depth));
    if (!isPlainObject(node)) return node;
    if (typeof node.$ref === "string") {
      const m = node.$ref.match(/^#\/\$defs\/(.+)$/);
      if (m && cyclic.has(m[1])) {
        return { $ref: `#/$defs/${m[1]}_d${Math.min(depth, maxDepth)}` };
      }
      return { $ref: node.$ref };
    }
    const out: JsonObj = {};
    for (const [k, v] of Object.entries(node)) {
      out[k] = rewriteRefs(v, depth);
    }
    return out;
  };

  const newDefs: JsonObj = {};
  for (const [k, v] of Object.entries(srcDefs)) {
    if (!cyclic.has(k)) {
      newDefs[k] = rewriteRefs(v, 1);
      continue;
    }
    for (let d = 1; d <= maxDepth; d++) {
      if (d < maxDepth) {
        newDefs[`${k}_d${d}`] = rewriteRefs(v, d + 1);
      } else {
        // Leaf layer: drop any union branch that references a cyclic def.
        if (isPlainObject(v) && Array.isArray(v.anyOf)) {
          const leafBranches = v.anyOf.filter((branch) => {
            const r = refsOf(branch);
            for (const dep of r) {
              if (cyclic.has(dep)) return false;
            }
            return true;
          });
          newDefs[`${k}_d${d}`] = {
            anyOf: leafBranches.length > 0
              ? rewriteRefs(leafBranches, d)
              : [{ type: "null" }],
          };
        } else {
          newDefs[`${k}_d${d}`] = { type: "null" };
        }
      }
    }
  }

  const rootWithoutDefs: JsonObj = {};
  for (const [k, v] of Object.entries(recursiveSchema)) {
    if (k === "$defs") continue;
    rootWithoutDefs[k] = rewriteRefs(v, 1);
  }
  return { ...rootWithoutDefs, $defs: newDefs };
}

/**
 * Deduplicates repeated string enums (length >= 3) into shared non-cyclic `$defs`
 * entries (`enum_0`, `enum_1`, ...) to drastically reduce per-call schema tokens.
 */
function deduplicateEnums(schema: JsonObj): JsonObj {
  const counts = new Map<string, { def: JsonObj; count: number }>();

  const countWalk = (node: unknown): void => {
    if (Array.isArray(node)) {
      for (const item of node) countWalk(item);
      return;
    }
    if (!isPlainObject(node)) return;
    if (
      node.type === "string" &&
      Array.isArray(node.enum) &&
      node.enum.length >= 3 &&
      node.enum.every((x) => typeof x === "string")
    ) {
      const key = JSON.stringify(node.enum);
      const existing = counts.get(key);
      if (existing) {
        existing.count++;
      } else {
        counts.set(key, { def: { type: "string", enum: node.enum }, count: 1 });
      }
      return;
    }
    for (const v of Object.values(node)) countWalk(v);
  };
  countWalk(schema);

  const enumDefs = new Map<string, string>();
  const existingDefs = isPlainObject(schema.$defs) ? { ...(schema.$defs as JsonObj) } : {};
  let idx = 0;
  for (const [key, entry] of counts) {
    if (entry.count >= 2) {
      const name = `enum_${idx++}`;
      enumDefs.set(key, name);
      existingDefs[name] = entry.def;
    }
  }
  if (enumDefs.size === 0) return schema;

  const replaceWalk = (node: unknown): unknown => {
    if (Array.isArray(node)) return node.map(replaceWalk);
    if (!isPlainObject(node)) return node;
    if (
      node.type === "string" &&
      Array.isArray(node.enum) &&
      node.enum.length >= 3 &&
      node.enum.every((x) => typeof x === "string")
    ) {
      const name = enumDefs.get(JSON.stringify(node.enum));
      if (name) return { $ref: `#/$defs/${name}` };
    }
    const out: JsonObj = {};
    for (const [k, v] of Object.entries(node)) {
      if (k === "$defs") continue;
      out[k] = replaceWalk(v);
    }
    return out;
  };

  const replaced = replaceWalk(schema) as JsonObj;
  replaced.$defs = existingDefs;
  return replaced;
}

export function canonicalJsonSchema(): JsonObj {
  return z.toJSONSchema(SpecSchema, {
    target: "draft-2020-12",
  }) as JsonObj;
}

export function modelJsonSchema(): JsonObj {
  const raw = z.toJSONSchema(ModelEnvelopeSchema, {
    target: "draft-2020-12",
  }) as JsonObj;
  return deduplicateEnums(strictify(raw, raw) as JsonObj);
}

export function geminiJsonSchema(unrolledDepth = 6): {
  recursive: JsonObj;
  unrolled: JsonObj;
} {
  const recursive = modelJsonSchema();
  const unrolled = unrollAcyclicDefs(recursive, unrolledDepth);
  return { recursive, unrolled };
}
