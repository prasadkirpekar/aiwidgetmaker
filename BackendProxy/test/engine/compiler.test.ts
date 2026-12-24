import { describe, expect, it } from "bun:test";
import { compile, ERROR_CODES, type CompileError } from "../../src/engine/compile";
import { VALID_FIXTURES } from "../../src/engine/export/fixtures";
import type { Capabilities, Spec } from "../../src/engine/schema";

function baseSpec(): Spec {
  return structuredClone(VALID_FIXTURES[0].spec);
}

function expectError(
  raw: string | object,
  code: CompileError["code"],
  opts: {
    mode?: "build" | "edit";
    prompt?: string;
    baseSpec?: Spec;
    capabilities?: Capabilities;
    pathIncludes?: string;
  } = {}
): CompileError {
  const res = compile(raw, {
    mode: opts.mode ?? "build",
    prompt: opts.prompt ?? "Build a widget",
    baseSpec: opts.baseSpec,
    capabilities: opts.capabilities,
  });
  expect(res.ok).toBe(false);
  if (res.ok) throw new Error("unreachable");
  const match = res.errors.find(
    (e) => e.code === code && (!opts.pathIncludes || e.path.includes(opts.pathIncludes))
  );
  if (!match) {
    throw new Error(
      `Expected error code '${code}'${opts.pathIncludes ? ` at '${opts.pathIncludes}'` : ""}, got: ${JSON.stringify(res.errors)}`
    );
  }
  return match;
}

describe("valid fixtures", () => {
  for (const fx of VALID_FIXTURES) {
    it(`compiles fixture ${fx.id} with 0 errors`, () => {
      const res = compile(fx.spec, {
        mode: fx.mode,
        prompt: fx.prompt,
        capabilities: fx.capabilities,
      });
      if (!res.ok) {
        throw new Error(`Fixture ${fx.id} failed: ${JSON.stringify(res.errors)}`);
      }
      expect(res.spec.format).toBe(2);
      expect(res.spec.id).toBeTruthy();
      expect(Object.keys(res.state.values).length).toBe(fx.spec.state.length);
    });
  }

  it("unwraps fenced model envelope with designBrief and notice", () => {
    const wrapped = [
      "Here is your widget:",
      "```json",
      JSON.stringify({
        designBrief: {
          palette: "Cobalt to plum",
          voice: "geometric",
          hero: "Delay metric",
          interaction: "Stepper",
        },
        notice: "Live transit data isn't connected yet.",
        spec: baseSpec(),
      }),
      "```",
    ].join("\n");
    const res = compile(wrapped, { mode: "build", prompt: "Tozai delay" });
    expect(res.ok).toBe(true);
    if (!res.ok) return;
    expect(res.notice).toBe("Live transit data isn't connected yet.");
    expect(res.designBrief?.voice).toBe("geometric");
  });
});

describe("lossless cleanup", () => {
  it("normalizes enum casing, trims strings, strips strict-mode nulls, coerces numeric strings", () => {
    const spec = baseSpec() as unknown as Record<string, unknown>;
    spec.title = "  Tozai Delay  ";
    (spec.style as Record<string, unknown>).theme = "COBALT";
    (spec.style as Record<string, unknown>).accent = "Amber";
    (spec.style as Record<string, unknown>).pattern = null;
    ((spec.state as Array<Record<string, unknown>>)[0]).initial = "3";
    const res = compile(spec, { mode: "build", prompt: "Tozai" });
    expect(res.ok).toBe(true);
    if (!res.ok) return;
    expect(res.spec.title).toBe("Tozai Delay");
    expect(res.spec.style.theme).toBe("cobalt");
    expect(res.spec.style.accent).toBe("amber");
    expect(res.spec.style.pattern).toBeUndefined();
    expect(res.state.values.delayMin).toBe(3);
  });
});

describe("error code coverage (every ERROR_CODE)", () => {
  it("parse", () => {
    expectError("not json at all", "parse", { pathIncludes: "root" });
  });

  it("schema", () => {
    const s = baseSpec() as unknown as Record<string, unknown>;
    s.title = "";
    expectError(s, "schema", { pathIncludes: "title" });
  });

  it("unknown_ref", () => {
    const s = baseSpec();
    s.layout.slots.primary = { type: "text", content: "{doesNotExist}", style: "metric" };
    expectError(s, "unknown_ref", { pathIncludes: "layout.slots.primary" });
  });

  it("type_mismatch", () => {
    const s = baseSpec();
    s.state.push({ key: "note", type: "text", initial: "hi" });
    s.layout.slots.actions = { type: "stepper", value: "note", step: 1 };
    expectError(s, "type_mismatch", { pathIncludes: "actions.value" });
  });

  it("duplicate_key", () => {
    const s = baseSpec();
    s.state.push({ key: "delayMin", type: "number", initial: 1 });
    expectError(s, "duplicate_key", { pathIncludes: "state[1].key" });
  });

  it("invalid_option", () => {
    const s = baseSpec();
    s.state.push({ key: "mode", type: "choice", options: ["A", "B"], initial: "C" });
    expectError(s, "invalid_option", { pathIncludes: "state[1].initial" });
  });

  it("expr_arity", () => {
    const s = baseSpec();
    s.derived = [{ key: "status", expr: { op: "if", args: [{ ref: "delayMin" }, "Yes"] } }];
    expectError(s, "expr_arity", { pathIncludes: "derived[0].expr" });
  });

  it("expr_arity with empty args array (allowed by JSON Schema for Gemini, rejected by compiler)", () => {
    const s = baseSpec();
    s.derived = [{ key: "status", expr: { op: "add", args: [] } }];
    expectError(s, "expr_arity", { pathIncludes: "derived[0].expr" });
  });

  it("stack shell with extra header slot fails with layout_rule (not silently stripped)", () => {
    const s = baseSpec();
    s.layout = {
      shell: "stack",
      slots: {
        header: { type: "text", content: "TOP", style: "kicker" },
        primary: { type: "text", content: "{delayMin} min", style: "metric" },
      },
    };
    expectError(s, "layout_rule", { pathIncludes: "layout.slots.header" });
  });

  it("expr_type", () => {
    const s = baseSpec();
    s.derived = [{ key: "status", expr: { op: "add", args: ["a", 2] } }];
    expectError(s, "expr_type", { pathIncludes: "derived[0].expr" });
  });

  it("expr_depth", () => {
    const s = baseSpec();
    // Depth 7 nested add
    const deep = {
      op: "add",
      args: [{ op: "add", args: [{ op: "add", args: [{ op: "add", args: [{ op: "add", args: [{ op: "add", args: [{ op: "add", args: [1, 1] }, 1] }, 1] }, 1] }, 1] }, 1] }, 1],
    };
    s.derived = [{ key: "status", expr: deep as never }];
    expectError(s, "expr_depth", { pathIncludes: "derived[0].expr" });
  });

  it("expr_cycle", () => {
    const s = baseSpec();
    s.derived = [
      { key: "status", expr: { ref: "other" } },
      { key: "other", expr: { ref: "status" } },
    ];
    expectError(s, "expr_cycle", { pathIncludes: "derived[" });
  });

  it("source_unavailable", () => {
    const s = baseSpec();
    s.sources = [{ id: "wx", kind: "weather" }];
    expectError(s, "source_unavailable", {
      pathIncludes: "sources[0].kind",
      capabilities: {
        platform: "ios",
        sources: { weather: "unavailable" },
        custom: [],
      },
    });
  });

  it("unknown_field", () => {
    const s = baseSpec();
    s.sources = [{ id: "wx", kind: "weather" }];
    s.state = [{ key: "delayMin", type: "number", initial: 0, from: { source: "wx", field: "nonExistent" } }];
    expectError(s, "unknown_field", {
      pathIncludes: "state[0].from.field",
      capabilities: {
        platform: "ios",
        sources: { weather: "available" },
        custom: [],
      },
    });
  });

  it("calendar_not_requested", () => {
    const s = baseSpec();
    s.sources = [{ id: "cal", kind: "calendar" }];
    expectError(s, "calendar_not_requested", {
      pathIncludes: "sources[0].kind",
      prompt: "Track Tozai line train delays",
      capabilities: {
        platform: "ios",
        sources: { calendar: "granted" },
        custom: [],
      },
    });
  });

  it("refresh_without_source", () => {
    const s = baseSpec();
    s.sources = [];
    s.layout.slots.actions = {
      type: "actionButton",
      label: "Refresh",
      action: { type: "refresh" },
    };
    expectError(s, "refresh_without_source", { pathIncludes: "actions.action" });
  });

  it("dead_control", () => {
    const s = baseSpec();
    s.state.push({ key: "unused", type: "number", initial: 0 });
    s.layout.slots.actions = { type: "stepper", value: "unused", step: 1 };
    expectError(s, "dead_control", { pathIncludes: "actions" });
  });

  it("url_not_https", () => {
    const s = baseSpec();
    s.layout.slots.actions = {
      type: "actionButton",
      label: "Open",
      action: { type: "openURL", url: "http://example.com" },
    };
    expectError(s, "url_not_https", { pathIncludes: "actions.action.url" });
  });

  it("unknown_icon", () => {
    const s = baseSpec();
    s.layout.slots.header = { type: "icon", name: "not-a-real-icon-xyz" };
    expectError(s, "unknown_icon", { pathIncludes: "header.name" });
  });

  it("layout_overflow", () => {
    const s = baseSpec();
    s.family = "medium";
    s.layout.shell = "chartCard";
    s.layout.slots = {
      header: { type: "badge", label: "BIG", color: "amber" },
      primary: { type: "qrCode", content: "https://aiwidgetmaker.app", size: 140 },
      secondary: { type: "text", content: "{delayMin} min", style: "metric" },
    };
    expectError(s, "layout_overflow", { pathIncludes: "layout" });
  });

  it("layout_rule", () => {
    const s = baseSpec();
    s.family = "small";
    s.state.push({ key: "items", type: "checklist", initial: [{ label: "A", done: false }] });
    s.layout.slots.secondary = { type: "checklist", items: "items" };
    expectError(s, "layout_rule", { pathIncludes: "layout.slots.secondary" });
  });

  it("sanity: ERROR_CODES list matches all tested codes", () => {
    expect(ERROR_CODES.length).toBe(19);
  });
});

describe("production regressions (D1 rows #17-#20)", () => {
  it("(a) 2-arg if fails with expr_arity", () => {
    const s = baseSpec();
    s.derived = [{ key: "status", expr: { op: "if", args: ["Delayed", "On time"] } }];
    expectError(s, "expr_arity", { pathIncludes: "derived[0].expr" });
  });

  it("(b) checklist initial: [false, false, false] fails with schema", () => {
    const s = baseSpec() as unknown as Record<string, unknown>;
    (s.state as unknown[]).push({
      key: "reminders",
      type: "checklist",
      initial: [false, false, false],
    });
    expectError(s, "schema", { pathIncludes: "state.1.initial" });
  });

  it("(c) edit returning a different id is pinned to baseSpec.id with warning", () => {
    const base = baseSpec();
    base.id = "w-original-id";
    const edited = baseSpec();
    edited.id = "w-custom-539d8187";
    edited.family = "large"; // unrequested resize too
    const res = compile(edited, {
      mode: "edit",
      prompt: "Redesign widget to track tozai line delay",
      baseSpec: base,
    });
    expect(res.ok).toBe(true);
    if (!res.ok) return;
    expect(res.spec.id).toBe("w-original-id");
    expect(res.spec.family).toBe("medium");
    expect(res.warnings.some((w) => w.code === "id_pinned")).toBe(true);
    expect(res.warnings.some((w) => w.code === "family_pinned")).toBe(true);
  });

  it("(d) if with numeric condition fails with expr_type (never coerced to $bind)", () => {
    const s = baseSpec();
    s.derived = [{ key: "status", expr: { op: "if", args: [{ ref: "delayMin" }, "Delayed", "On time"] } }];
    expectError(s, "expr_type", { pathIncludes: "derived[0].expr.args[0]" });
  });

  it("(e) refresh button without source fails with refresh_without_source", () => {
    const s = baseSpec();
    s.sources = [];
    s.layout.slots.actions = {
      type: "actionButton",
      label: "Refresh",
      tone: "subtle",
      action: { type: "refresh" },
    };
    expectError(s, "refresh_without_source", { pathIncludes: "layout.slots.actions.action" });
  });

  it("(f) dynamic {imageUrl} and {articleUrl} placeholders pass when bound to text state keys, while http:// stays blocked", () => {
    const caps: Capabilities = {
      platform: "ios",
      sources: { weather: "available" },
      custom: [
        {
          id: "src_bing",
          kind: "rest",
          name: "Bing Wallpaper",
          fields: [
            { name: "imageUrl", type: "text" },
            { name: "articleUrl", type: "text" },
          ],
        },
      ],
    };

    const okSpec = baseSpec();
    okSpec.sources = [{ id: "bing", kind: "src_bing", refresh: "hourly" }];
    okSpec.state = [
      { key: "imageUrl", type: "text", initial: "", from: { source: "bing", field: "imageUrl" } },
      { key: "articleUrl", type: "text", initial: "https://www.bing.com", from: { source: "bing", field: "articleUrl" } },
    ];
    okSpec.derived = [];
    okSpec.layout = {
      shell: "stack",
      slots: {
        primary: {
          type: "zStack",
          children: [
            { type: "image", url: "{imageUrl}", height: 116, fit: "fill" },
            { type: "actionButton", label: "Open", action: { type: "openURL", url: "{articleUrl}" } },
          ],
        },
      },
    };
    const okRes = compile(okSpec, { mode: "build", prompt: "Bing wallpaper", capabilities: caps });
    expect(okRes.ok).toBe(true);

    const badInitial = structuredClone(okSpec);
    badInitial.state[0].initial = "http://insecure.example/a.png";
    expectError(badInitial, "url_not_https", {
      capabilities: caps,
      prompt: "Bing wallpaper",
      pathIncludes: "layout.slots.primary.children[0].url",
    });
  });

  it("(g) oversized medium image gives actionable height hint", () => {
    const s = baseSpec();
    s.family = "medium";
    s.layout = {
      shell: "stack",
      slots: {
        primary: {
          type: "zStack",
          children: [{ type: "image", url: "https://example.com/pic.jpg", height: 158 }],
        },
      },
    };
    const err = expectError(s, "layout_overflow");
    expect(err.hint).toContain("image.height");
  });
});
