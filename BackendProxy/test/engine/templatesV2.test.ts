import { describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { compile } from "../../src/engine/compile";
import { convertV1ToV2, resolveSemanticIcon } from "../../src/engine/convertV1";
import { evaluateDerived, interpolate } from "../../src/engine/runtime";
import type { Spec, WidgetNode } from "../../src/engine/schema";

const v1SeedPath = resolve(import.meta.dir, "../../scripts/templates_seed.json");
const v2SeedPath = resolve(import.meta.dir, "../../scripts/templates_v2_seed.json");

describe("v2 migrated templates (all 142)", () => {
  const v1Data = JSON.parse(readFileSync(v1SeedPath, "utf8")) as {
    templates: Array<{ id: string; title: string; category: string }>;
  };
  const v2Data = JSON.parse(readFileSync(v2SeedPath, "utf8")) as {
    format: number;
    count: number;
    templates: Array<{
      id: string;
      title: string;
      category: string;
      description: string;
      family: string;
      spec: Spec;
      initialState: { values: Record<string, unknown>; undo: unknown[] };
    }>;
  };

  it("matches all 142 IDs, categories, and titles from v1 seed", () => {
    expect(v2Data.format).toBe(2);
    expect(v2Data.count).toBe(142);
    expect(v2Data.templates.length).toBe(142);

    const v1Map = new Map(v1Data.templates.map((t) => [t.id, t]));
    for (const t of v2Data.templates) {
      const orig = v1Map.get(t.id);
      expect(orig).toBeTruthy();
      expect(t.title).toBe(orig!.title);
      expect(t.category).toBe(orig!.category);
      expect(t.spec.format).toBe(2);
      expect(t.spec.id).toBe(t.id);
    }
  });

  it("all 142 v2 templates compile with 0 errors and 0 unresolved placeholders", () => {
    const fixedNow = new Date("2026-12-24T00:00:00.000Z");
    for (const t of v2Data.templates) {
      const res = compile(t.spec, {
        mode: "build",
        prompt: `${t.title} ${t.description}`,
      });
      if (!res.ok) {
        throw new Error(`Template ${t.id} failed compile: ${JSON.stringify(res.errors)}`);
      }
      const derived = evaluateDerived(res.spec, res.state.values, fixedNow);
      const stateTypes: Record<string, string> = {};
      for (const d of res.spec.state) stateTypes[d.key] = d.type;

      const check = (txt: unknown, where: string) => {
        if (typeof txt !== "string" || !txt.includes("{")) return;
        const resolved = interpolate(txt, res.state.values, derived, stateTypes);
        if (/\{[a-zA-Z0-9_.-]+\}/.test(resolved)) {
          throw new Error(`Template ${t.id} has unresolved placeholder at ${where}: '${resolved}'`);
        }
      };
      const walk = (n: WidgetNode, p: string) => {
        if (n.type === "text" || n.type === "qrCode") check(n.content, p);
        if (n.type === "badge" || n.type === "progressBar" || n.type === "gauge" || n.type === "stepper") {
          check(n.label, p);
        }
        if (Array.isArray(n.children)) {
          (n.children as WidgetNode[]).forEach((c, i) => walk(c, `${p}[${i}]`));
        }
      };
      for (const [slotName, node] of Object.entries(res.spec.layout.slots)) {
        if (node) walk(node, slotName);
      }
    }
  });
});

describe("convertV1ToV2 edge cases", () => {
  it("resolves arrow.down.right.circle.fill to semantic icon without fallback", () => {
    const warnings: string[] = [];
    expect(resolveSemanticIcon("arrow.down.right.circle.fill", warnings)).toBe("arrow-down-right");
    expect(warnings.length).toBe(0);
  });

  it("synthesizes tasksRemainingLabel derived expression from checklist", () => {
    const { spec } = convertV1ToV2({
      spec: {
        id: "test-checklist",
        title: "Top 3",
        surfaceTheme: "cream",
        customBgHex: "FBF7EE",
        customInkHex: "1C1917",
        preferredFamily: "medium",
        rootNode: {
          type: "vStack",
          children: [
            { type: "badge", label: "{tasksRemainingLabel}", color: "teal", bindKey: "tasksRemainingLabel" },
            { type: "checklist", itemsBindKey: "tasks", checkedColor: "teal" },
          ],
        },
      },
      initialSnapshot: {
        checklists: {
          tasks: [
            { label: "A", done: true },
            { label: "B", done: false },
          ],
        },
      },
    });
    expect(spec.style.custom?.bg).toBe("#FBF7EE");
    expect(spec.style.custom?.ink).toBe("#1C1917");
    const compiled = compile(spec, { mode: "build", prompt: "Top 3 checklist" });
    expect(compiled.ok).toBe(true);
    if (!compiled.ok) return;
    const derived = evaluateDerived(compiled.spec, compiled.state.values);
    expect(derived.tasksRemainingLabel).toBe("1 left");
  });

  it("converts toggleButton string 'ON'/'OFF' to boolean flag state", () => {
    const { spec } = convertV1ToV2({
      spec: {
        id: "test-toggle",
        title: "Journal",
        surfaceTheme: "emerald",
        preferredFamily: "small",
        rootNode: {
          type: "vStack",
          children: [
            { type: "toggleButton", label: "Wrote", stateKey: "wrote", icon: "book.closed.fill" },
          ],
        },
      },
      initialSnapshot: { strings: { wrote: "ON" } },
    });
    const decl = spec.state.find((d) => d.key === "wrote");
    expect(decl?.type).toBe("flag");
    expect(decl?.initial).toBe(true);
    const compiled = compile(spec, { mode: "build", prompt: "Journal toggle" });
    expect(compiled.ok).toBe(true);
  });

  it("hoists statePicker options into choice state", () => {
    const { spec } = convertV1ToV2({
      spec: {
        id: "test-picker",
        title: "Dinner",
        surfaceTheme: "amber",
        preferredFamily: "medium",
        rootNode: {
          type: "vStack",
          children: [
            { type: "statePicker", stateKey: "dinner", options: ["Tacos", "Ramen", "Pizza"], color: "amber" },
          ],
        },
      },
      initialSnapshot: { strings: { dinner: "Ramen" } },
    });
    const decl = spec.state.find((d) => d.key === "dinner");
    expect(decl?.type).toBe("choice");
    if (decl?.type === "choice") {
      expect(decl.options).toEqual(["Tacos", "Ramen", "Pizza"]);
      expect(decl.initial).toBe("Ramen");
    }
    const compiled = compile(spec, { mode: "build", prompt: "Dinner picker" });
    expect(compiled.ok).toBe(true);
  });
});
