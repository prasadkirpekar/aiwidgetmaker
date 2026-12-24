import { describe, expect, it } from "bun:test";
import { compile } from "../../src/engine/compile";
import {
  buildCapabilitiesPromptBlock,
  buildRepairPrompts,
  buildSchemaCatalog,
  buildSystemPrompt,
  buildUserPrompt,
  GOLDEN_EXAMPLES_V2,
} from "../../src/engine/prompts";
import {
  EXPR_OPS,
  ICON_NAMES,
  ShellSchema,
  StateTypeSchema,
} from "../../src/engine/schema";
import { VALID_FIXTURES } from "../../src/engine/export/fixtures";

describe("v2 prompts & schema-generated catalog", () => {
  const catalog = buildSchemaCatalog();

  it("includes every shell, state type, expression op, node type, and action type", () => {
    for (const s of ShellSchema.options) expect(catalog).toContain(s);
    for (const st of StateTypeSchema.options) expect(catalog).toContain(st);
    for (const op of EXPR_OPS) expect(catalog).toContain(op);

    const nodeTypes = [
      "vStack", "hStack", "zStack", "grid", "spacer", "divider",
      "icon", "image", "qrCode", "mapSnapshot",
      "text", "badge", "deltaBadge", "bulletList",
      "dotMatrix", "progressBar", "progressRing", "activityRings", "gauge",
      "barChart", "sparkline", "heatmap", "stackedBar",
      "weekStrip", "miniCalendar", "relativeDate",
      "scoreGrid", "checklist", "actionButton", "toggleButton", "stepper", "quickAddRow", "statePicker",
      "when",
    ];
    for (const nt of nodeTypes) expect(catalog).toContain(nt);

    const actionTypes = [
      "increment", "toggleItem", "toggleFlag", "cycle", "set",
      "undo", "openURL", "refresh", "askAI", "confirmWrite",
    ];
    for (const at of actionTypes) expect(catalog).toContain(at);

    for (const icon of ICON_NAMES.slice(0, 20)) expect(catalog).toContain(icon);
  });

  it("every golden example compiles with 0 errors", () => {
    expect(GOLDEN_EXAMPLES_V2.length).toBeGreaterThanOrEqual(3);
    for (const ex of GOLDEN_EXAMPLES_V2) {
      const isCal = ex.envelope.spec.sources?.some((s) => s.kind === "calendar");
      const res = compile(ex.envelope, {
        mode: "build",
        prompt: isCal ? "Morning calendar meeting brief" : "Build widget",
        capabilities: isCal
          ? {
              platform: "ios",
              sources: { calendar: "granted", reminders: "denied", health: "unavailable", weather: "available" },
              custom: [],
            }
          : undefined,
      });
      if (!res.ok) {
        throw new Error(`Golden example '${ex.label}' failed: ${JSON.stringify(res.errors)}`);
      }
      expect(res.spec.format).toBe(2);
    }
  });

  it("capabilities prompt hides denied/unavailable sources and exposes granted & custom sources", () => {
    const block = buildCapabilitiesPromptBlock({
      platform: "android",
      sources: {
        calendar: "granted",
        reminders: "granted", // not supported on android!
        health: "denied",
        weather: "available",
      },
      custom: [
        {
          id: "myOdpt",
          kind: "rest",
          name: "Tokyo Transit API",
          fields: [{ name: "delayMin", type: "number" }],
        },
      ],
    });
    expect(block).toContain('kind="calendar"');
    expect(block).toContain('kind="weather"');
    expect(block).toContain('kind="myOdpt"');
    expect(block).not.toContain('kind="reminders"');
    expect(block).not.toContain('kind="health"');
    expect(block).toContain("notice");
  });

  it("edit and repair prompts include baseSpec and structured error hints", () => {
    const base = VALID_FIXTURES[0].spec;
    const sys = buildSystemPrompt({ mode: "edit" });
    expect(sys).toContain("NEVER return a partial patch");
    const usr = buildUserPrompt({ mode: "edit", prompt: "Change color to slate", baseSpec: base });
    expect(usr).toContain(base.id!);
    const rep = buildRepairPrompts({
      mode: "edit",
      prompt: "Redesign Tozai",
      baseSpec: base,
      failingOutput: '{"spec":{}}',
      errors: [{ path: "layout.slots.header", code: "layout_rule", message: "bad slot", hint: "use primary" }],
    });
    expect(rep.userPrompt).toContain("[layout_rule]");
    expect(rep.userPrompt).toContain("layout.slots.header");
    expect(rep.userPrompt).toContain(base.id!);
  });
});
