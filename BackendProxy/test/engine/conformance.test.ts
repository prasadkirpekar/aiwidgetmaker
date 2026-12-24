import { describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { applyAction, evaluateDerived, initialState, interpolate } from "../../src/engine/runtime";
import { VALID_FIXTURES, type ActionVector, type ExpressionVector, type PlaceholderVector } from "../../src/engine/export/fixtures";
import type { Spec } from "../../src/engine/schema";

const schemaRoot = resolve(import.meta.dir, "../../../shared/schema");
const conformanceDir = resolve(schemaRoot, "conformance");

describe("conformance vectors", () => {
  const exprVectors = JSON.parse(readFileSync(resolve(conformanceDir, "expressions.json"), "utf8")) as ExpressionVector[];
  const placeholderVectors = JSON.parse(readFileSync(resolve(conformanceDir, "placeholders.json"), "utf8")) as PlaceholderVector[];
  const actionVectors = JSON.parse(readFileSync(resolve(conformanceDir, "actions.json"), "utf8")) as ActionVector[];

  it("has minimum required vector counts", () => {
    expect(exprVectors.length).toBeGreaterThanOrEqual(25);
    expect(placeholderVectors.length).toBeGreaterThanOrEqual(15);
    expect(actionVectors.length).toBeGreaterThanOrEqual(15);
  });

  for (const v of exprVectors) {
    it(`expr: ${v.name}`, () => {
      const spec: Spec = {
        ...VALID_FIXTURES[0].spec,
        state: v.input.state,
        derived: v.input.derived,
      };
      const st = initialState(spec);
      const out = evaluateDerived(spec, st.values, new Date(v.input.now));
      expect(out).toEqual(v.expected as never);
    });
  }

  for (const v of placeholderVectors) {
    it(`placeholder: ${v.name}`, () => {
      const out = interpolate(
        v.input.template,
        v.input.values as never,
        v.input.derived as never,
        v.input.stateTypes
      );
      expect(out).toBe(v.expected);
    });
  }

  for (const v of actionVectors) {
    it(`action: ${v.name}`, () => {
      const spec: Spec = { ...VALID_FIXTURES[0].spec, state: v.input.state };
      let st = initialState(spec);
      for (const act of v.input.actions) st = applyAction(spec, st, act);
      expect(st.values).toEqual(v.expected.values as never);
      expect(st.undo.length).toBe(v.expected.undoLength);
    });
  }
});

describe("exported JSON Schema strict invariants", () => {
  function assertStrictObjects(node: unknown, path: string): void {
    if (Array.isArray(node)) {
      node.forEach((item, i) => assertStrictObjects(item, `${path}[${i}]`));
      return;
    }
    if (!node || typeof node !== "object") return;
    const obj = node as Record<string, unknown>;
    if (obj.properties && typeof obj.properties === "object" && !Array.isArray(obj.properties)) {
      const propKeys = Object.keys(obj.properties as Record<string, unknown>);
      expect(obj.additionalProperties).toBe(false);
      expect(Array.isArray(obj.required)).toBe(true);
      const reqSet = new Set(obj.required as string[]);
      for (const k of propKeys) {
        if (!reqSet.has(k)) {
          throw new Error(`Missing required key '${k}' at ${path}`);
        }
      }
    } else if (obj.type === "object" && !obj.$ref) {
      expect(obj.additionalProperties).toBe(false);
    }
    for (const [k, v] of Object.entries(obj)) {
      assertStrictObjects(v, `${path}.${k}`);
    }
  }

  it("model schema satisfies strict mode rules", () => {
    const schema = JSON.parse(readFileSync(resolve(schemaRoot, "widget-v2.model.schema.json"), "utf8"));
    assertStrictObjects(schema, "model");
  });

  it("model schema stack branch only allows slots.primary", () => {
    const schema = JSON.parse(readFileSync(resolve(schemaRoot, "widget-v2.model.schema.json"), "utf8")) as Record<string, unknown>;
    const specProps = ((schema.properties as Record<string, unknown>).spec as Record<string, unknown>).properties as Record<string, unknown>;
    const layout = specProps.layout as { anyOf?: Array<{ properties?: { shell?: { const?: string }; slots?: { properties?: Record<string, unknown>; required?: string[]; additionalProperties?: boolean } } }> };
    expect(Array.isArray(layout.anyOf)).toBe(true);
    const stackBranch = layout.anyOf!.find((b) => b.properties?.shell?.const === "stack");
    expect(stackBranch).toBeTruthy();
    expect(Object.keys(stackBranch!.properties!.slots!.properties!)).toEqual(["primary"]);
    expect(stackBranch!.properties!.slots!.required).toEqual(["primary"]);
    expect(stackBranch!.properties!.slots!.additionalProperties).toBe(false);
  });

  it("unrolled schema satisfies strict mode rules and has zero cycles", () => {
    const schema = JSON.parse(readFileSync(resolve(schemaRoot, "widget-v2.model.unrolled.schema.json"), "utf8"));
    assertStrictObjects(schema, "unrolled");
    const defs = (schema.$defs ?? {}) as Record<string, unknown>;
    const refsOf = (n: unknown, out = new Set<string>()): Set<string> => {
      if (Array.isArray(n)) n.forEach((x) => refsOf(x, out));
      else if (n && typeof n === "object") {
        const rec = n as Record<string, unknown>;
        if (typeof rec.$ref === "string") {
          const m = rec.$ref.match(/^#\/\$defs\/(.+)$/);
          if (m) out.add(m[1]);
        }
        Object.values(rec).forEach((v) => refsOf(v, out));
      }
      return out;
    };
    const adj = new Map<string, Set<string>>();
    for (const [k, v] of Object.entries(defs)) adj.set(k, refsOf(v));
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
    for (const k of Object.keys(defs)) {
      expect(reaches(k, k)).toBe(false);
    }
  });
});
