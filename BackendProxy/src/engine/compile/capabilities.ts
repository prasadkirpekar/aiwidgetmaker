import { BUILTIN_MANIFEST_BY_KIND } from "../../sources/manifests";
import { isValidIconName, type Capabilities, type Expr, type LeafWidgetAction, type Spec, type StateType, type WidgetAction, type WidgetNode } from "../schema";
import { extractPlaceholders } from "./references";
import type { CompileError } from "./types";

const CALENDAR_PROMPT_RE = /calendar|meeting|schedule|agenda|event|reminder|to-?do/i;

function collectExprRefs(expr: Expr, out: Set<string>): void {
  if (!expr || typeof expr !== "object") return;
  if ("ref" in expr) {
    out.add(expr.ref);
    return;
  }
  for (const a of expr.args) collectExprRefs(a, out);
}

function isValidHttpsOrPlaceholder(
  url: string,
  stateByKey: Map<string, Spec["state"][number]>,
  derivedKeys: Set<string>
): boolean {
  const trimmed = url.trim();
  const purePlaceholder = trimmed.match(/^\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}$/);
  if (purePlaceholder) {
    const key = purePlaceholder[1];
    const decl = stateByKey.get(key);
    if (decl) {
      if (decl.type !== "text") return false;
      if (typeof decl.initial === "string" && decl.initial.trim().length > 0) {
        return decl.initial.trim().toLowerCase().startsWith("https://");
      }
      return true;
    }
    return derivedKeys.has(key);
  }
  if (!trimmed.toLowerCase().startsWith("https://")) return false;
  const safe = trimmed.replace(/\{[a-zA-Z][a-zA-Z0-9_]{0,31}\}/g, "placeholder");
  try {
    const parsed = new URL(safe);
    return parsed.protocol === "https:" && parsed.hostname.length > 0;
  } catch {
    return false;
  }
}

export function checkCapabilities(
  spec: Spec,
  prompt: string,
  capabilities?: Capabilities
): CompileError[] {
  const errors: CompileError[] = [];
  const sources = spec.sources ?? [];
  const sourceById = new Map(sources.map((s) => [s.id, s]));
  const stateByKey = new Map(spec.state.map((s) => [s.key, s]));
  const derivedKeys = new Set((spec.derived ?? []).map((d) => d.key));
  const customById = new Map((capabilities?.custom ?? []).map((c) => [c.id, c]));
  const calendarRequested = CALENDAR_PROMPT_RE.test(prompt);

  // 1. Validate declared sources against manifests + capabilities + params
  for (let i = 0; i < sources.length; i++) {
    const src = sources[i];
    const manifest = BUILTIN_MANIFEST_BY_KIND.get(src.kind);
    const custom = customById.get(src.kind);

    if ((src.kind === "calendar" || src.kind === "reminders") && !calendarRequested) {
      errors.push({
        path: `sources[${i}].kind`,
        code: "calendar_not_requested",
        message: `Source '${src.kind}' may only be bound when the user explicitly asks about calendar, meetings, schedule, or reminders.`,
        hint: "Remove this source and use local state instead.",
      });
      continue;
    }

    if (!manifest && !custom) {
      errors.push({
        path: `sources[${i}].kind`,
        code: "source_unavailable",
        message: `Data source '${src.kind}' is not available on this device.`,
        hint: "Use only sources reported in capabilities, or design an honest manual tracker with notice.",
      });
      continue;
    }

    if (manifest) {
      if (!capabilities) {
        errors.push({
          path: `sources[${i}].kind`,
          code: "source_unavailable",
          message: `Data source '${src.kind}' cannot be used because no device capabilities were provided.`,
          hint: "Design a manual widget with local state and set notice.",
        });
        continue;
      }
      if (!manifest.platforms.includes(capabilities.platform)) {
        errors.push({
          path: `sources[${i}].kind`,
          code: "source_unavailable",
          message: `Data source '${src.kind}' is not supported on platform '${capabilities.platform}'.`,
          hint: "Design an honest manual tracker and explain in notice.",
        });
        continue;
      }
      const status = capabilities.sources[src.kind];
      if (!status || status === "denied" || status === "unavailable") {
        errors.push({
          path: `sources[${i}].kind`,
          code: "source_unavailable",
          message: `Data source '${src.kind}' is '${status ?? "unavailable"}'.`,
          hint: "Design an honest manual tracker and explain in notice.",
        });
      }

      // Validate src.params against manifest.params
      const manifestParamByName = new Map(manifest.params.map((p) => [p.name, p]));
      const suppliedParams = src.params ?? [];
      const seenParamNames = new Set<string>();
      for (let pi = 0; pi < suppliedParams.length; pi++) {
        const param = suppliedParams[pi];
        if (seenParamNames.has(param.name)) {
          errors.push({
            path: `sources[${i}].params[${pi}].name`,
            code: "duplicate_key",
            message: `Duplicate source param '${param.name}' on '${src.kind}'.`,
            hint: "Specify each parameter at most once.",
          });
          continue;
        }
        seenParamNames.add(param.name);
        const def = manifestParamByName.get(param.name);
        if (!def) {
          const allowed = manifest.params.map((p) => p.name);
          errors.push({
            path: `sources[${i}].params[${pi}].name`,
            code: "unknown_field",
            message: `Source '${src.kind}' does not accept param '${param.name}'.`,
            hint:
              allowed.length > 0
                ? `Allowed params for '${src.kind}': ${allowed.join(", ")}.`
                : `Source '${src.kind}' accepts no params; omit 'params'.`,
          });
          continue;
        }
        const actualType =
          typeof param.value === "string"
            ? "text"
            : typeof param.value === "number"
              ? "number"
              : "flag";
        if (actualType !== def.type) {
          errors.push({
            path: `sources[${i}].params[${pi}].value`,
            code: "type_mismatch",
            message: `Param '${param.name}' on '${src.kind}' expects '${def.type}', got '${actualType}'.`,
            hint: `Pass a ${def.type} value for '${param.name}'.`,
          });
        }
      }
      for (const def of manifest.params) {
        if (def.required && !seenParamNames.has(def.name)) {
          errors.push({
            path: `sources[${i}].params`,
            code: "schema",
            message: `Source '${src.kind}' requires param '${def.name}'.`,
            hint: `Add { name: "${def.name}", value: ... } to sources[${i}].params.`,
          });
        }
      }
    }
  }

  // 2. Validate state.from.field against manifest or custom source fields
  for (let i = 0; i < spec.state.length; i++) {
    const decl = spec.state[i];
    if (!decl.from) continue;
    const src = sourceById.get(decl.from.source);
    if (!src) continue;
    const manifest = BUILTIN_MANIFEST_BY_KIND.get(src.kind);
    const custom = customById.get(src.kind);
    const fields = manifest?.fields ?? custom?.fields;
    if (!fields) continue;
    const match = fields.find((f) => f.name === decl.from!.field);
    if (!match) {
      errors.push({
        path: `state[${i}].from.field`,
        code: "unknown_field",
        message: `Source '${src.kind}' does not provide field '${decl.from.field}'.`,
        hint: `Use one of: ${fields.map((f) => f.name).join(", ")}.`,
      });
    } else if (match.type !== decl.type) {
      errors.push({
        path: `state[${i}].type`,
        code: "type_mismatch",
        message: `State '${decl.key}' has type '${decl.type}', but '${src.kind}.${match.name}' provides '${match.type as StateType}'.`,
        hint: `Change state '${decl.key}' type to '${match.type}'.`,
      });
    }
  }

  // 3. Collect rendered refs (transitively through derived expressions) for dead-control detection
  const directRenderedRefs = new Set<string>();
  const mutatingControls: Array<{ path: string; key: string; kind: string }> = [];
  const undoControls: Array<{ path: string }> = [];
  const refreshControls: Array<{ path: string }> = [];

  function checkIcon(name: unknown, path: string): void {
    if (typeof name === "string" && !isValidIconName(name)) {
      errors.push({
        path,
        code: "unknown_icon",
        message: `Unknown icon '${name}'.`,
        hint: "Pick a semantic icon from shared/icons.json (e.g. 'train', 'drop', 'calendar') or an iOS SF Symbol prefixed with 'sf:' (e.g. 'sf:figure.run').",
      });
    }
  }

  function recordLeafAction(action: LeafWidgetAction, path: string): void {
    switch (action.type) {
      case "increment":
      case "toggleItem":
      case "toggleFlag":
      case "cycle":
      case "set":
      case "pushSeries":
        mutatingControls.push({ path, key: action.key, kind: action.type });
        break;
      case "reset": {
        const targetKeys = action.keys ?? spec.state.filter((d) => !d.from).map((d) => d.key);
        if (targetKeys.length === 0) {
          mutatingControls.push({ path, key: "__reset_all__", kind: "reset" });
        } else {
          for (const k of targetKeys) {
            mutatingControls.push({ path, key: k, kind: "reset" });
          }
        }
        break;
      }
    }
  }

  function recordAction(action: WidgetAction, path: string): void {
    switch (action.type) {
      case "increment":
      case "toggleItem":
      case "toggleFlag":
      case "cycle":
      case "set":
      case "reset":
      case "pushSeries":
        recordLeafAction(action, path);
        break;
      case "batch":
        for (let i = 0; i < action.actions.length; i++) {
          recordLeafAction(action.actions[i], `${path}.actions[${i}]`);
        }
        break;
      case "undo":
        undoControls.push({ path });
        break;
      case "refresh":
        refreshControls.push({ path });
        break;
      case "openURL":
        if (!isValidHttpsOrPlaceholder(action.url, stateByKey, derivedKeys)) {
          errors.push({
            path: `${path}.url`,
            code: "url_not_https",
            message: `openURL '${action.url}' must be a valid https:// URL.`,
            hint: "Use an https:// URL or a string state placeholder like {imageUrl}.",
          });
        }
        break;
      case "confirmWrite": {
        const src = sourceById.get(action.source);
        if (src) {
          const manifest = BUILTIN_MANIFEST_BY_KIND.get(src.kind);
          if (manifest && !manifest.writes.some((w) => w.name === action.write)) {
            errors.push({
              path: `${path}.write`,
              code: "unknown_field",
              message: `Source '${src.kind}' does not declare write tool '${action.write}'.`,
              hint:
                manifest.writes.length === 0
                  ? `Source '${src.kind}' is read-only (no write tools available); remove confirmWrite.`
                  : `Available write tools for '${src.kind}': ${manifest.writes.map((w) => w.name).join(", ")}.`,
            });
          } else {
            const custom = customById.get(src.kind);
            if (custom && !(custom.writes ?? []).some((w) => w.name === action.write)) {
              const allowed = (custom.writes ?? []).map((w) => w.name);
              errors.push({
                path: `${path}.write`,
                code: "unknown_field",
                message: `Custom source '${src.kind}' does not allow write tool '${action.write}'.`,
                hint:
                  allowed.length === 0
                    ? `Custom source '${src.kind}' is read-only; remove confirmWrite.`
                    : `Allowed write tools: ${allowed.join(", ")}.`,
              });
            }
          }
        }
        break;
      }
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
        if (node.action) {
          recordAction(node.action as WidgetAction, `${path}.action`);
        }
        const kids = (node.children as WidgetNode[]) ?? [];
        for (let i = 0; i < kids.length; i++) walk(kids[i], `${path}.children[${i}]`);
        break;
      }
      case "when":
        collectExprRefs(node.condition as Expr, directRenderedRefs);
        walk(node.show as WidgetNode, `${path}.show`);
        if (node.otherwise) walk(node.otherwise as WidgetNode, `${path}.otherwise`);
        break;
      case "icon":
        checkIcon(node.name, `${path}.name`);
        break;
      case "image":
        if (node.fallbackIcon !== undefined) checkIcon(node.fallbackIcon, `${path}.fallbackIcon`);
        if (typeof node.url === "string") {
          for (const k of extractPlaceholders(node.url)) directRenderedRefs.add(k);
          if (!isValidHttpsOrPlaceholder(node.url, stateByKey, derivedKeys)) {
            errors.push({
              path: `${path}.url`,
              code: "url_not_https",
              message: `image.url '${node.url}' must be a valid https:// URL.`,
              hint: "Use an https:// URL or a string state placeholder like {imageUrl}.",
            });
          }
        }
        break;
      case "qrCode":
        if (typeof node.content === "string") {
          for (const k of extractPlaceholders(node.content)) directRenderedRefs.add(k);
        }
        break;
      case "mapSnapshot":
        if (node.latitude && typeof node.latitude === "object" && "ref" in (node.latitude as object)) {
          directRenderedRefs.add((node.latitude as { ref: string }).ref);
        }
        if (node.longitude && typeof node.longitude === "object" && "ref" in (node.longitude as object)) {
          directRenderedRefs.add((node.longitude as { ref: string }).ref);
        }
        break;
      case "text":
        if (typeof node.content === "string") {
          for (const k of extractPlaceholders(node.content)) directRenderedRefs.add(k);
        }
        break;
      case "badge":
        if (typeof node.label === "string") {
          for (const k of extractPlaceholders(node.label)) directRenderedRefs.add(k);
        }
        break;
      case "deltaBadge":
        directRenderedRefs.add(String(node.value));
        break;
      case "bulletList":
        directRenderedRefs.add(String(node.items));
        break;
      case "dotMatrix":
      case "progressBar":
      case "progressRing":
        directRenderedRefs.add(String(node.value));
        if (typeof node.goal === "string") directRenderedRefs.add(node.goal);
        if (typeof node.label === "string") {
          for (const k of extractPlaceholders(node.label)) directRenderedRefs.add(k);
        }
        break;
      case "activityRings":
        for (const r of (node.rings as Array<{ value: string; goal: string | number }>) ?? []) {
          directRenderedRefs.add(r.value);
          if (typeof r.goal === "string") directRenderedRefs.add(r.goal);
        }
        break;
      case "gauge":
        directRenderedRefs.add(String(node.value));
        if (typeof node.label === "string") {
          for (const k of extractPlaceholders(node.label)) directRenderedRefs.add(k);
        }
        break;
      case "barChart":
        directRenderedRefs.add(String(node.values));
        if (typeof node.labels === "string") directRenderedRefs.add(node.labels);
        break;
      case "sparkline":
      case "heatmap":
        directRenderedRefs.add(String(node.values));
        break;
      case "stackedBar":
        for (const seg of (node.segments as Array<{ value: string }>) ?? []) {
          directRenderedRefs.add(seg.value);
        }
        break;
      case "weekStrip":
      case "miniCalendar":
        if (typeof node.highlightedDays === "string") directRenderedRefs.add(node.highlightedDays);
        break;
      case "relativeDate":
        directRenderedRefs.add(String(node.date));
        break;
      case "scoreGrid": {
        const left = node.left as { value: string; action: WidgetAction };
        const right = node.right as { value: string; action: WidgetAction };
        directRenderedRefs.add(left.value);
        directRenderedRefs.add(right.value);
        recordAction(left.action, `${path}.left.action`);
        recordAction(right.action, `${path}.right.action`);
        break;
      }
      case "checklist": {
        const key = String(node.items);
        directRenderedRefs.add(key);
        mutatingControls.push({ path, key, kind: "checklist" });
        break;
      }
      case "actionButton":
        if (typeof node.label === "string") {
          for (const k of extractPlaceholders(node.label)) directRenderedRefs.add(k);
        }
        recordAction(node.action as WidgetAction, `${path}.action`);
        break;
      case "toggleButton": {
        if (node.icon !== undefined) checkIcon(node.icon, `${path}.icon`);
        const key = String(node.value);
        directRenderedRefs.add(key);
        mutatingControls.push({ path, key, kind: "toggleButton" });
        break;
      }
      case "stepper": {
        const key = String(node.value);
        if (typeof node.label === "string") {
          for (const k of extractPlaceholders(node.label)) directRenderedRefs.add(k);
        }
        mutatingControls.push({ path, key, kind: "stepper" });
        break;
      }
      case "quickAddRow": {
        const key = String(node.value);
        mutatingControls.push({ path, key, kind: "quickAddRow" });
        break;
      }
      case "statePicker": {
        const key = String(node.value);
        directRenderedRefs.add(key);
        mutatingControls.push({ path, key, kind: "statePicker" });
        break;
      }
    }
  }

  for (const [slotName, node] of Object.entries(spec.layout.slots)) {
    if (node) walk(node, `layout.slots.${slotName}`);
  }

  if (spec.accessory) {
    if (spec.accessory.icon !== undefined) checkIcon(spec.accessory.icon, "accessory.icon");
    for (const k of extractPlaceholders(spec.accessory.title)) directRenderedRefs.add(k);
    if (spec.accessory.subtitle) {
      for (const k of extractPlaceholders(spec.accessory.subtitle)) directRenderedRefs.add(k);
    }
    if (spec.accessory.progress) {
      directRenderedRefs.add(spec.accessory.progress.value);
      if (typeof spec.accessory.progress.goal === "string") {
        directRenderedRefs.add(spec.accessory.progress.goal);
      }
    }
  }

  // Expand derived dependency closure
  const derivedByKey = new Map((spec.derived ?? []).map((d) => [d.key, d.expr]));
  const renderedKeys = new Set<string>(directRenderedRefs);
  const queue = [...directRenderedRefs];
  while (queue.length > 0) {
    const key = queue.pop()!;
    const expr = derivedByKey.get(key);
    if (!expr) continue;
    const refs = new Set<string>();
    collectExprRefs(expr, refs);
    for (const r of refs) {
      if (!renderedKeys.has(r)) {
        renderedKeys.add(r);
        queue.push(r);
      }
    }
  }

  // 4. refresh{} requires at least one declared source
  if (refreshControls.length > 0 && sources.length === 0) {
    for (const ctrl of refreshControls) {
      errors.push({
        path: ctrl.path,
        code: "refresh_without_source",
        message: "refresh action requires at least one live data source in spec.sources.",
        hint: "Remove the Refresh button or bind a real available source.",
      });
    }
  }

  // 5. Dead-control checks
  for (const ctrl of mutatingControls) {
    if (
      ctrl.kind === "checklist" ||
      ctrl.kind === "toggleButton" ||
      ctrl.kind === "statePicker" ||
      ctrl.kind === "reset"
    ) {
      continue;
    }
    if (!renderedKeys.has(ctrl.key)) {
      errors.push({
        path: ctrl.path,
        code: "dead_control",
        message: `Control '${ctrl.kind}' mutates '${ctrl.key}', which is not displayed anywhere in the widget.`,
        hint: `Display '{${ctrl.key}}' (or a derived value using it) in a visible node.`,
      });
    }
  }

  if (undoControls.length > 0 && mutatingControls.length === 0) {
    for (const ctrl of undoControls) {
      errors.push({
        path: ctrl.path,
        code: "dead_control",
        message: "undo button has no mutating control in this widget to undo.",
        hint: "Remove the Undo button or add an interactive control.",
      });
    }
  }

  return errors;
}
