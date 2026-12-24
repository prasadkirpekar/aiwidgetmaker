import type { Expr, Spec, StateType, WidgetAction, WidgetNode } from "../schema";
import type { CompileError } from "./types";

const PLACEHOLDER_RE = /\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}/g;

export type ValueTypeInfo = {
  type: StateType | "unknown";
  origin: "state" | "derived";
  options?: string[];
  checklistLength?: number;
};

export function extractPlaceholders(text: string): string[] {
  const out: string[] = [];
  PLACEHOLDER_RE.lastIndex = 0;
  let m: RegExpExecArray | null;
  while ((m = PLACEHOLDER_RE.exec(text)) !== null) {
    out.push(m[1]);
  }
  return out;
}

export function buildSymbolTable(
  spec: Spec,
  derivedTypes: Map<string, StateType | "unknown">
): {
  symbols: Map<string, ValueTypeInfo>;
  errors: CompileError[];
} {
  const symbols = new Map<string, ValueTypeInfo>();
  const errors: CompileError[] = [];

  for (let i = 0; i < spec.state.length; i++) {
    const decl = spec.state[i];
    if (symbols.has(decl.key)) {
      errors.push({
        path: `state[${i}].key`,
        code: "duplicate_key",
        message: `Duplicate state key '${decl.key}'.`,
        hint: "Use unique key names across state and derived.",
      });
      continue;
    }
    if (decl.type === "choice") {
      if (!decl.options.includes(decl.initial)) {
        errors.push({
          path: `state[${i}].initial`,
          code: "invalid_option",
          message: `Choice initial value '${decl.initial}' is not in options [${decl.options.join(", ")}].`,
          hint: "Set initial to one of the declared options.",
        });
      }
      if (new Set(decl.options).size !== decl.options.length) {
        errors.push({
          path: `state[${i}].options`,
          code: "invalid_option",
          message: `Choice '${decl.key}' contains duplicate options.`,
          hint: "Make every option label unique.",
        });
      }
    }
    if (decl.type === "number" && decl.min !== undefined && decl.max !== undefined && decl.max <= decl.min) {
      errors.push({
        path: `state[${i}].max`,
        code: "schema",
        message: `State '${decl.key}' max (${decl.max}) must be greater than min (${decl.min}).`,
        hint: "Set max > min.",
      });
    }
    symbols.set(decl.key, {
      type: decl.type,
      origin: "state",
      options: decl.type === "choice" ? decl.options : undefined,
      checklistLength: decl.type === "checklist" ? decl.initial.length : undefined,
    });
  }

  const derived = spec.derived ?? [];
  for (let i = 0; i < derived.length; i++) {
    const decl = derived[i];
    if (symbols.has(decl.key)) {
      errors.push({
        path: `derived[${i}].key`,
        code: "duplicate_key",
        message: `Derived key '${decl.key}' collides with an existing state or derived key.`,
        hint: "Rename the derived key so all keys are unique.",
      });
      continue;
    }
    symbols.set(decl.key, {
      type: derivedTypes.get(decl.key) ?? "unknown",
      origin: "derived",
    });
  }

  return { symbols, errors };
}

export function checkReferences(
  spec: Spec,
  symbols: Map<string, ValueTypeInfo>
): CompileError[] {
  const errors: CompileError[] = [];
  const sourceIds = new Set((spec.sources ?? []).map((s) => s.id));

  // Check source IDs unique & state.from.source resolves
  const seenSources = new Set<string>();
  for (let i = 0; i < (spec.sources ?? []).length; i++) {
    const src = spec.sources![i];
    if (seenSources.has(src.id)) {
      errors.push({
        path: `sources[${i}].id`,
        code: "duplicate_key",
        message: `Duplicate source id '${src.id}'.`,
        hint: "Use unique IDs in spec.sources.",
      });
    }
    seenSources.add(src.id);
  }
  for (let i = 0; i < spec.state.length; i++) {
    const decl = spec.state[i];
    if (decl.from && !sourceIds.has(decl.from.source)) {
      errors.push({
        path: `state[${i}].from.source`,
        code: "unknown_ref",
        message: `State '${decl.key}' references unknown source '${decl.from.source}'.`,
        hint: "Declare the source in spec.sources or remove 'from'.",
      });
    }
  }

  function requireRef(
    key: string,
    path: string,
    expected?: StateType[],
    requireState?: boolean
  ): ValueTypeInfo | null {
    const info = symbols.get(key);
    if (!info) {
      errors.push({
        path,
        code: "unknown_ref",
        message: `Unknown state/derived key '${key}'.`,
        hint: "Declare this key in spec.state or spec.derived.",
      });
      return null;
    }
    if (requireState && info.origin !== "state") {
      errors.push({
        path,
        code: "type_mismatch",
        message: `Control targets derived key '${key}'; mutating actions require a state key.`,
        hint: "Point the interactive control at a key in spec.state.",
      });
      return info;
    }
    if (expected && info.type !== "unknown" && !expected.includes(info.type)) {
      errors.push({
        path,
        code: "type_mismatch",
        message: `Key '${key}' has type '${info.type}', expected ${expected.join("|")}.`,
        hint: `Change '${key}' to type ${expected[0]} or bind a compatible key.`,
      });
    }
    return info;
  }

  function checkPlaceholders(text: string, path: string): void {
    for (const key of extractPlaceholders(text)) {
      if (!symbols.has(key)) {
        errors.push({
          path,
          code: "unknown_ref",
          message: `Placeholder '{${key}}' does not match any state or derived key.`,
          hint: `Add '${key}' to spec.state or spec.derived, or fix the placeholder name.`,
        });
      }
    }
  }

  function checkExprRefs(expr: Expr, path: string): void {
    if (!expr || typeof expr !== "object") return;
    if ("ref" in expr) {
      requireRef(expr.ref, path);
      return;
    }
    for (let i = 0; i < expr.args.length; i++) {
      checkExprRefs(expr.args[i], `${path}.args[${i}]`);
    }
  }

  function checkAction(action: WidgetAction, path: string): void {
    switch (action.type) {
      case "increment":
        if (action.step === 0) {
          errors.push({
            path: `${path}.step`,
            code: "schema",
            message: "increment.step must be non-zero.",
            hint: "Use a positive or negative step such as 1 or -1.",
          });
        }
        requireRef(action.key, `${path}.key`, ["number"], true);
        break;
      case "toggleItem": {
        const info = requireRef(action.key, `${path}.key`, ["checklist"], true);
        if (info?.checklistLength !== undefined && action.index >= info.checklistLength) {
          errors.push({
            path: `${path}.index`,
            code: "invalid_option",
            message: `toggleItem index ${action.index} out of bounds for checklist '${action.key}' (length ${info.checklistLength}).`,
            hint: `Use an index in 0..${Math.max(0, info.checklistLength - 1)}.`,
          });
        }
        break;
      }
      case "toggleFlag":
        requireRef(action.key, `${path}.key`, ["flag"], true);
        break;
      case "cycle":
        requireRef(action.key, `${path}.key`, ["choice"], true);
        break;
      case "set": {
        const info = requireRef(action.key, `${path}.key`, ["choice"], true);
        if (info?.options && !info.options.includes(action.value)) {
          errors.push({
            path: `${path}.value`,
            code: "invalid_option",
            message: `Action set value '${action.value}' is not in options [${info.options.join(", ")}] for '${action.key}'.`,
            hint: "Choose one of the declared options.",
          });
        }
        break;
      }
      case "openURL":
        checkPlaceholders(action.url, `${path}.url`);
        break;
      case "confirmWrite":
        if (!sourceIds.has(action.source)) {
          errors.push({
            path: `${path}.source`,
            code: "unknown_ref",
            message: `confirmWrite references unknown source '${action.source}'.`,
            hint: "Declare the source in spec.sources.",
          });
        }
        break;
      case "undo":
      case "refresh":
      case "askAI":
        break;
    }
  }

  function walk(node: WidgetNode, path: string): void {
    switch (node.type) {
      case "vStack":
      case "hStack":
      case "zStack":
      case "grid": {
        const children = (node.children as WidgetNode[]) ?? [];
        for (let i = 0; i < children.length; i++) {
          walk(children[i], `${path}.children[${i}]`);
        }
        break;
      }
      case "when":
        checkExprRefs(node.condition as Expr, `${path}.condition`);
        walk(node.show as WidgetNode, `${path}.show`);
        if (node.otherwise) walk(node.otherwise as WidgetNode, `${path}.otherwise`);
        break;
      case "text":
        checkPlaceholders(String(node.content ?? ""), `${path}.content`);
        break;
      case "badge":
        checkPlaceholders(String(node.label ?? ""), `${path}.label`);
        break;
      case "image":
        checkPlaceholders(String(node.url ?? ""), `${path}.url`);
        break;
      case "qrCode":
        checkPlaceholders(String(node.content ?? ""), `${path}.content`);
        break;
      case "mapSnapshot": {
        const lat = node.latitude;
        const lon = node.longitude;
        if (lat && typeof lat === "object" && "ref" in (lat as object)) {
          requireRef((lat as { ref: string }).ref, `${path}.latitude.ref`, ["number"]);
        } else if (typeof lat === "number" && (lat < -90 || lat > 90)) {
          errors.push({
            path: `${path}.latitude`,
            code: "schema",
            message: `latitude ${lat} out of range (-90..90).`,
            hint: "Provide a valid latitude.",
          });
        }
        if (lon && typeof lon === "object" && "ref" in (lon as object)) {
          requireRef((lon as { ref: string }).ref, `${path}.longitude.ref`, ["number"]);
        } else if (typeof lon === "number" && (lon < -180 || lon > 180)) {
          errors.push({
            path: `${path}.longitude`,
            code: "schema",
            message: `longitude ${lon} out of range (-180..180).`,
            hint: "Provide a valid longitude.",
          });
        }
        break;
      }
      case "deltaBadge":
        requireRef(String(node.value), `${path}.value`, ["number"]);
        break;
      case "bulletList":
        requireRef(String(node.items), `${path}.items`, ["list"]);
        break;
      case "dotMatrix":
        requireRef(String(node.value), `${path}.value`, ["number"]);
        requireRef(String(node.goal), `${path}.goal`, ["number"]);
        break;
      case "progressBar":
        requireRef(String(node.value), `${path}.value`, ["number"]);
        requireRef(String(node.goal), `${path}.goal`, ["number"]);
        if (typeof node.label === "string") checkPlaceholders(node.label, `${path}.label`);
        break;
      case "progressRing":
        requireRef(String(node.value), `${path}.value`, ["number"]);
        requireRef(String(node.goal), `${path}.goal`, ["number"]);
        break;
      case "activityRings": {
        const rings = (node.rings as Array<{ value: string; goal: string }>) ?? [];
        for (let i = 0; i < rings.length; i++) {
          requireRef(rings[i].value, `${path}.rings[${i}].value`, ["number"]);
          requireRef(rings[i].goal, `${path}.rings[${i}].goal`, ["number"]);
        }
        break;
      }
      case "gauge": {
        requireRef(String(node.value), `${path}.value`, ["number"]);
        const min = typeof node.min === "number" ? node.min : 0;
        const max = typeof node.max === "number" ? node.max : 0;
        if (max <= min) {
          errors.push({
            path: `${path}.max`,
            code: "schema",
            message: `gauge.max (${max}) must be greater than min (${min}).`,
            hint: "Set max > min.",
          });
        }
        if (typeof node.label === "string") checkPlaceholders(node.label, `${path}.label`);
        break;
      }
      case "barChart":
        requireRef(String(node.values), `${path}.values`, ["series"]);
        if (typeof node.labels === "string") requireRef(node.labels, `${path}.labels`, ["list"]);
        break;
      case "sparkline":
      case "heatmap":
        requireRef(String(node.values), `${path}.values`, ["series"]);
        break;
      case "stackedBar": {
        const segs = (node.segments as Array<{ value: string }>) ?? [];
        for (let i = 0; i < segs.length; i++) {
          requireRef(segs[i].value, `${path}.segments[${i}].value`, ["number"]);
        }
        break;
      }
      case "weekStrip":
      case "miniCalendar":
        if (typeof node.highlightedDays === "string") {
          requireRef(node.highlightedDays, `${path}.highlightedDays`, ["series"]);
        }
        break;
      case "relativeDate":
        requireRef(String(node.date), `${path}.date`, ["date"]);
        break;
      case "scoreGrid": {
        const left = node.left as { value: string; action: WidgetAction };
        const right = node.right as { value: string; action: WidgetAction };
        requireRef(left.value, `${path}.left.value`, ["number"]);
        requireRef(right.value, `${path}.right.value`, ["number"]);
        checkAction(left.action, `${path}.left.action`);
        checkAction(right.action, `${path}.right.action`);
        break;
      }
      case "checklist":
        requireRef(String(node.items), `${path}.items`, ["checklist"], true);
        break;
      case "actionButton":
        checkPlaceholders(String(node.label ?? ""), `${path}.label`);
        checkAction(node.action as WidgetAction, `${path}.action`);
        break;
      case "toggleButton":
        requireRef(String(node.value), `${path}.value`, ["flag"], true);
        break;
      case "stepper":
        requireRef(String(node.value), `${path}.value`, ["number"], true);
        if (typeof node.label === "string") checkPlaceholders(node.label, `${path}.label`);
        break;
      case "quickAddRow": {
        requireRef(String(node.value), `${path}.value`, ["number"], true);
        const amounts = (node.amounts as number[]) ?? [];
        if (amounts.some((a) => a === 0)) {
          errors.push({
            path: `${path}.amounts`,
            code: "schema",
            message: "quickAddRow.amounts must contain only non-zero numbers.",
            hint: "Use non-zero deltas such as [250, 500].",
          });
        }
        break;
      }
      case "statePicker":
        requireRef(String(node.value), `${path}.value`, ["choice"], true);
        break;
      default:
        break;
    }
  }

  for (const [slotName, node] of Object.entries(spec.layout.slots)) {
    if (node) walk(node, `layout.slots.${slotName}`);
  }

  if (spec.accessory) {
    checkPlaceholders(spec.accessory.title, "accessory.title");
    if (spec.accessory.subtitle) {
      checkPlaceholders(spec.accessory.subtitle, "accessory.subtitle");
    }
  }

  return errors;
}
