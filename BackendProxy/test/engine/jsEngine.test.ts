import { describe, expect, it } from "bun:test";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import {
  FONTS,
  ICONS,
  applyAction,
  createWidgetInstance,
  evaluateDerived,
  initialState,
  interpolate,
} from "../../../shared/widget-engine/widget-engine.js";
import {
  VALID_FIXTURES,
  type ActionVector,
  type ExpressionVector,
  type PlaceholderVector,
} from "../../src/engine/export/fixtures";

const repoRoot = resolve(import.meta.dir, "../../..");
const conformanceDir = resolve(repoRoot, "shared/schema/conformance");
const v2SeedPath = resolve(repoRoot, "BackendProxy/scripts/templates_v2_seed.json");

// ---------------------------------------------------------------------------
// Minimal headless DOM shim for verifying createWidgetInstance renders & clicks
// ---------------------------------------------------------------------------

class FakeNode {
  childNodes: FakeNode[] = [];
  parentNode: FakeNode | null = null;
  textContent = "";

  appendChild<T extends FakeNode>(child: T): T {
    if (child instanceof FakeDocumentFragment) {
      for (const c of [...child.childNodes]) this.appendChild(c);
      child.childNodes = [];
      return child;
    }
    if (child.parentNode) {
      child.parentNode.childNodes = child.parentNode.childNodes.filter((n) => n !== child);
    }
    child.parentNode = this;
    this.childNodes.push(child);
    return child;
  }

  replaceChild(next: FakeNode, prev: FakeNode) {
    const idx = this.childNodes.indexOf(prev);
    if (idx !== -1) {
      prev.parentNode = null;
      next.parentNode = this;
      this.childNodes[idx] = next;
    }
  }

  get firstElementChild(): FakeElement | null {
    return (this.childNodes.find((n) => n instanceof FakeElement) as FakeElement | undefined) ?? null;
  }

  getAllText(): string {
    if (this.childNodes.length === 0) return this.textContent;
    return this.childNodes.map((n) => n.getAllText()).join(" ");
  }
}

class FakeDocumentFragment extends FakeNode {}

class FakeStyle {
  private map = new Map<string, string>();
  [key: string]: unknown;

  setProperty(k: string, v: string) {
    this.map.set(k, v);
  }
  getPropertyValue(k: string) {
    return this.map.get(k) ?? "";
  }
}

class FakeElement extends FakeNode {
  tagName: string;
  className = "";
  type = "";
  clientWidth = 340;
  dataset: Record<string, string> = {};
  attrs: Record<string, string> = {};
  style = new FakeStyle();
  listeners = new Map<string, Array<(ev: unknown) => void>>();

  constructor(tag: string) {
    super();
    this.tagName = tag.toUpperCase();
  }

  setAttribute(k: string, v: string) {
    this.attrs[k] = v;
  }
  getAttribute(k: string) {
    return this.attrs[k];
  }

  set innerHTML(val: string) {
    if (val === "") {
      for (const c of this.childNodes) c.parentNode = null;
      this.childNodes = [];
      this.textContent = "";
    }
  }

  addEventListener(type: string, fn: (ev: unknown) => void) {
    const list = this.listeners.get(type) ?? [];
    list.push(fn);
    this.listeners.set(type, list);
  }

  click() {
    const list = this.listeners.get("click") ?? [];
    const ev = { preventDefault() {}, stopPropagation() {} };
    for (const fn of list) fn(ev);
  }

  private matchesSelector(el: FakeElement, selector: string): boolean {
    if (selector.startsWith(".")) {
      const want = selector.slice(1).split(".").filter(Boolean);
      const have = el.className.split(/\s+/).filter(Boolean);
      return want.every((c) => have.includes(c));
    }
    return el.tagName.toLowerCase() === selector.toLowerCase();
  }

  querySelector(selector: string): FakeElement | null {
    for (const child of this.childNodes) {
      if (child instanceof FakeElement) {
        if (this.matchesSelector(child, selector)) return child;
        const found = child.querySelector(selector);
        if (found) return found;
      }
    }
    return null;
  }

  querySelectorAll(selector: string): FakeElement[] {
    const out: FakeElement[] = [];
    const walk = (node: FakeNode) => {
      for (const child of node.childNodes) {
        if (child instanceof FakeElement) {
          if (this.matchesSelector(child, selector)) out.push(child);
          walk(child);
        }
      }
    };
    walk(this);
    return out;
  }
}

function withFakeDom<T>(fn: () => T): T {
  const prevDoc = (globalThis as Record<string, unknown>).document;
  (globalThis as Record<string, unknown>).document = {
    createElement: (tag: string) => new FakeElement(tag),
    createElementNS: (_ns: string, tag: string) => new FakeElement(tag),
    createDocumentFragment: () => new FakeDocumentFragment(),
  };
  try {
    return fn();
  } finally {
    if (prevDoc === undefined) {
      delete (globalThis as Record<string, unknown>).document;
    } else {
      (globalThis as Record<string, unknown>).document = prevDoc;
    }
  }
}

const TEST_THEMES = JSON.parse(
  JSON.stringify(require("../../src/themes").THEME_SWATCHES)
) as Record<string, unknown>;

describe("shared/widget-engine sync & registry parity", () => {
  it("keeps BackendProxy and website JS/CSS copies strictly in sync", () => {
    const canonicalJs = readFileSync(resolve(repoRoot, "shared/widget-engine/widget-engine.js"), "utf8");
    const backendJs = readFileSync(resolve(repoRoot, "BackendProxy/preview-src/widget-engine.js"), "utf8");
    const websiteJs = readFileSync(resolve(repoRoot, "website/src/lib/widgetEngine.js"), "utf8");
    const jsBanner = "// AUTO-GENERATED from shared/widget-engine/widget-engine.js — do not edit directly.\n";
    expect(backendJs).toBe(jsBanner + canonicalJs);
    expect(websiteJs).toBe(jsBanner + canonicalJs);

    const canonicalCss = readFileSync(resolve(repoRoot, "shared/widget-engine/widget.css"), "utf8");
    const backendCss = readFileSync(resolve(repoRoot, "BackendProxy/preview-src/widget.css"), "utf8");
    const websiteCss = readFileSync(resolve(repoRoot, "website/src/lib/widgetEngine.css"), "utf8");
    const cssBanner = "/* AUTO-GENERATED from shared/widget-engine/widget.css — do not edit directly. */\n";
    expect(backendCss).toBe(cssBanner + canonicalCss);
    expect(websiteCss).toBe(cssBanner + canonicalCss);
  });

  it("matches all 276 icons and all 11 fonts from shared registries", () => {
    const sharedIcons = JSON.parse(readFileSync(resolve(repoRoot, "shared/icons.json"), "utf8")) as Record<
      string,
      { sf: string; material: string }
    >;
    const sharedFonts = JSON.parse(readFileSync(resolve(repoRoot, "shared/fonts.json"), "utf8")) as Record<
      string,
      { web: string }
    >;

    expect(Object.keys(ICONS).sort()).toEqual(Object.keys(sharedIcons).sort());
    expect(Object.keys(ICONS).length).toBe(276);
    for (const [k, v] of Object.entries(sharedIcons)) {
      const entry = (ICONS as Record<string, { material: string; glyph: string }>)[k];
      expect(entry.material).toBe(v.material);
      expect(entry.glyph.length).toBeGreaterThan(0);
    }

    expect(Object.keys(FONTS).sort()).toEqual(Object.keys(sharedFonts).sort());
    expect(Object.keys(FONTS).length).toBe(11);
    for (const [k, v] of Object.entries(sharedFonts)) {
      expect((FONTS as Record<string, string>)[k]).toBe(v.web);
    }
  });
});

describe("shared/widget-engine conformance vectors (69 total)", () => {
  const exprVectors = JSON.parse(readFileSync(resolve(conformanceDir, "expressions.json"), "utf8")) as ExpressionVector[];
  const placeholderVectors = JSON.parse(readFileSync(resolve(conformanceDir, "placeholders.json"), "utf8")) as PlaceholderVector[];
  const actionVectors = JSON.parse(readFileSync(resolve(conformanceDir, "actions.json"), "utf8")) as ActionVector[];

  it("checks vector counts (34 / 17 / 18)", () => {
    expect(exprVectors.length).toBe(34);
    expect(placeholderVectors.length).toBe(17);
    expect(actionVectors.length).toBe(18);
  });

  for (const v of exprVectors) {
    it(`js expr: ${v.name}`, () => {
      const spec = { ...VALID_FIXTURES[0].spec, state: v.input.state, derived: v.input.derived };
      const st = initialState(spec);
      const out = evaluateDerived(spec, st.values, new Date(v.input.now));
      expect(out).toEqual(v.expected as never);
    });
  }

  for (const v of placeholderVectors) {
    it(`js placeholder: ${v.name}`, () => {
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
    it(`js action: ${v.name}`, () => {
      const spec = { ...VALID_FIXTURES[0].spec, state: v.input.state };
      let st = initialState(spec);
      for (const act of v.input.actions) st = applyAction(spec, st, act);
      expect(st.values).toEqual(v.expected.values as never);
      expect(st.undo.length).toBe(v.expected.undoLength);
    });
  }
});

describe("shared/widget-engine DOM rendering & interactions", () => {
  const v2Data = JSON.parse(readFileSync(v2SeedPath, "utf8")) as {
    templates: Array<{ id: string; title: string; spec: Record<string, unknown> }>;
  };
  const fixedNow = new Date("2026-12-24T00:00:00.000Z");

  it("renders all 11 fixtures at small, medium, and large with 0 unresolved placeholders", () => {
    withFakeDom(() => {
      for (const fix of VALID_FIXTURES) {
        for (const fam of ["small", "medium", "large"] as const) {
          const mount = new FakeElement("div");
          const inst = createWidgetInstance({
            mount: mount as unknown as HTMLElement,
            themes: TEST_THEMES,
            payload: { id: fix.id, spec: fix.spec as unknown as Record<string, unknown> },
            family: fam,
            now: fixedNow,
          });
          const card = mount.querySelector(".awm-widget");
          expect(card).not.toBeNull();
          const txt = card!.getAllText();
          expect(txt.match(/\{[a-zA-Z][a-zA-Z0-9_]{0,31}\}/g)).toBeNull();
          inst.destroy();
        }
      }
    });
  });

  it("renders all 142 v2 templates at small, medium, and large with 0 unresolved placeholders", () => {
    withFakeDom(() => {
      for (const t of v2Data.templates) {
        for (const fam of ["small", "medium", "large"] as const) {
          const mount = new FakeElement("div");
          const inst = createWidgetInstance({
            mount: mount as unknown as HTMLElement,
            themes: TEST_THEMES,
            payload: { id: t.id, title: t.title, spec: t.spec },
            family: fam,
            now: fixedNow,
          });
          const card = mount.querySelector(".awm-widget");
          expect(card).not.toBeNull();
          const unresolved = card!.getAllText().match(/\{[a-zA-Z][a-zA-Z0-9_]{0,31}\}/g);
          if (unresolved) {
            throw new Error(`Template ${t.id} (${fam}) has unresolved placeholders: ${unresolved.join(", ")}`);
          }
          inst.destroy();
        }
      }
    });
  });

  it("updates DOM live on stepper, quickAddRow, checklist, scoreGrid, toggleButton, statePicker, and undo clicks", () => {
    withFakeDom(() => {
      // 1. Stepper + derived status (01-tozai-manual)
      const tozaiFix = VALID_FIXTURES.find((f) => f.id === "01-tozai-manual")!;
      const m1 = new FakeElement("div");
      const i1 = createWidgetInstance({
        mount: m1 as unknown as HTMLElement,
        themes: TEST_THEMES,
        payload: { spec: tozaiFix.spec as unknown as Record<string, unknown> },
        family: "medium",
      });
      expect(m1.getAllText()).toContain("On time");
      const stepBtns = m1.querySelectorAll(".wn-step-btn");
      expect(stepBtns.length).toBe(2);
      stepBtns[1].click(); // +1 min
      expect(i1.getState().values.delayMin).toBe(1);
      expect(m1.getAllText()).toContain("Delayed");
      i1.destroy();

      // 2. QuickAdd + Undo (02-hydration-splitring)
      const hydFix = VALID_FIXTURES.find((f) => f.id === "02-hydration-splitring")!;
      const m2 = new FakeElement("div");
      const i2 = createWidgetInstance({
        mount: m2 as unknown as HTMLElement,
        themes: TEST_THEMES,
        payload: { spec: hydFix.spec as unknown as Record<string, unknown> },
        family: "medium",
      });
      const startMl = i2.getState().values.ml as number;
      m2.querySelectorAll(".wn-qbtn")[0].click();
      expect(i2.getState().values.ml).toBeGreaterThan(startMl);
      const undoBtn = m2.querySelector(".wn-btn.undo");
      if (undoBtn) {
        undoBtn.click();
        expect(i2.getState().values.ml).toBe(startMl);
      }
      i2.destroy();

      // 3. Checklist toggle
      const chkSpec = {
        format: 2,
        id: "test-checklist",
        title: "Tasks",
        family: "medium",
        style: { theme: "slate" },
        state: [
          {
            key: "items",
            type: "checklist",
            initial: [
              { label: "Alpha", done: false },
              { label: "Beta", done: false },
            ],
          },
        ],
        layout: {
          shell: "checklistCard",
          slots: {
            primary: { type: "checklist", items: "items", checkedColor: "mint" },
          },
        },
      };
      const m3 = new FakeElement("div");
      const i3 = createWidgetInstance({
        mount: m3 as unknown as HTMLElement,
        themes: TEST_THEMES,
        payload: { spec: chkSpec },
        family: "medium",
      });
      m3.querySelectorAll(".wn-check-row")[0].click();
      expect((i3.getState().values.items as Array<{ done: boolean }>)[0].done).toBe(true);
      i3.destroy();

      // 4. ScoreGrid + ToggleButton + StatePicker
      const comboSpec = {
        format: 2,
        id: "test-combo",
        title: "Combo",
        family: "large",
        style: { theme: "obsidian" },
        state: [
          { key: "home", type: "number", initial: 1, min: 0, max: 99 },
          { key: "away", type: "number", initial: 0, min: 0, max: 99 },
          { key: "active", type: "flag", initial: false },
          { key: "mode", type: "choice", options: ["Easy", "Hard"], initial: "Easy" },
        ],
        layout: {
          shell: "stack",
          slots: {
            primary: {
              type: "vStack",
              children: [
                {
                  type: "scoreGrid",
                  left: { label: "Home", value: "home", action: { type: "increment", key: "home", step: 1 } },
                  right: { label: "Away", value: "away", action: { type: "increment", key: "away", step: 1 } },
                },
                { type: "toggleButton", label: "Active", value: "active", onLabel: "LIVE", offLabel: "IDLE" },
                { type: "statePicker", value: "mode" },
                { type: "actionButton", label: "Undo", tone: "undoPill", action: { type: "undo" } },
              ],
            },
          },
        },
      };
      const m4 = new FakeElement("div");
      const i4 = createWidgetInstance({
        mount: m4 as unknown as HTMLElement,
        themes: TEST_THEMES,
        payload: { spec: comboSpec },
        family: "large",
      });
      m4.querySelectorAll(".wn-score-cell")[0].click();
      expect(i4.getState().values.home).toBe(2);
      m4.querySelector(".wn-btn.prom")!.click();
      expect(i4.getState().values.active).toBe(true);
      expect(m4.getAllText()).toContain("LIVE");
      m4.querySelectorAll(".wn-chip")[1].click();
      expect(i4.getState().values.mode).toBe("Hard");
      m4.querySelector(".wn-btn.undo")!.click();
      expect(i4.getState().values.mode).toBe("Easy");
      i4.destroy();
    });
  });

  it("skips unknown future node types safely without throwing", () => {
    withFakeDom(() => {
      const mount = new FakeElement("div");
      const inst = createWidgetInstance({
        mount: mount as unknown as HTMLElement,
        themes: TEST_THEMES,
        payload: {
          spec: {
            format: 2,
            id: "test-unknown-node",
            title: "Future Widget",
            family: "medium",
            style: { theme: "cobalt" },
            state: [],
            layout: {
              shell: "stack",
              slots: {
                primary: {
                  type: "vStack",
                  children: [
                    { type: "text", content: "Hello", style: "headline" },
                    { type: "futureNodeV3", mystery: 42 },
                  ],
                },
              },
            },
          },
        },
        family: "medium",
      });
      expect(mount.getAllText()).toContain("Hello");
      inst.destroy();
    });
  });
});
