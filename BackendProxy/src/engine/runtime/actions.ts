import type { LeafWidgetAction, Spec, WidgetAction } from "../schema";
import { evaluateDerived } from "./evaluate";
import { cloneValue, type StateValue, type UndoKeySnapshot, type WidgetState } from "./types";

const MAX_UNDO = 20;

function pushUndoEntry(
  undo: WidgetState["undo"],
  entry: WidgetState["undo"][number]
): WidgetState["undo"] {
  const next = [...undo, entry];
  if (next.length > MAX_UNDO) next.splice(0, next.length - MAX_UNDO);
  return next;
}

function applyLeafToValues(
  spec: Spec,
  declByKey: Map<string, Spec["state"][number]>,
  values: Record<string, StateValue>,
  action: LeafWidgetAction
): { nextValues: Record<string, StateValue>; changed: UndoKeySnapshot[] } {
  switch (action.type) {
    case "increment": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "number") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      const base = typeof cur === "number" && Number.isFinite(cur) ? cur : decl.initial;
      let next = base + action.step;
      if (action.wrap && decl.min !== undefined && decl.max !== undefined) {
        if (next > decl.max) next = decl.min;
        else if (next < decl.min) next = decl.max;
      } else {
        if (decl.min !== undefined && next < decl.min) next = decl.min;
        if (decl.max !== undefined && next > decl.max) next = decl.max;
      }
      if (next === base) return { nextValues: values, changed: [] };
      return {
        nextValues: { ...values, [action.key]: next },
        changed: [{ key: action.key, previous: cloneValue(base) }],
      };
    }

    case "toggleItem": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "checklist") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      if (!Array.isArray(cur) || action.index < 0 || action.index >= cur.length) {
        return { nextValues: values, changed: [] };
      }
      const nextList = (cur as Array<{ label: string; done: boolean }>).map((item, i) =>
        i === action.index ? { ...item, done: !item.done } : { ...item }
      );
      return {
        nextValues: { ...values, [action.key]: nextList },
        changed: [{ key: action.key, previous: cloneValue(cur) }],
      };
    }

    case "toggleFlag": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "flag") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      const base = typeof cur === "boolean" ? cur : decl.initial;
      return {
        nextValues: { ...values, [action.key]: !base },
        changed: [{ key: action.key, previous: cloneValue(base) }],
      };
    }

    case "cycle": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "choice" || decl.options.length === 0) {
        return { nextValues: values, changed: [] };
      }
      const cur = values[action.key];
      const curStr = typeof cur === "string" ? cur : decl.initial;
      const idx = decl.options.indexOf(curStr);
      const next = decl.options[(idx + 1) % decl.options.length];
      if (next === curStr) return { nextValues: values, changed: [] };
      return {
        nextValues: { ...values, [action.key]: next },
        changed: [{ key: action.key, previous: cloneValue(curStr) }],
      };
    }

    case "set": {
      const decl = declByKey.get(action.key);
      if (!decl) return { nextValues: values, changed: [] };
      const cur = values[action.key] ?? (decl.initial as StateValue);
      let target: StateValue | undefined;
      if (decl.type === "choice") {
        if (typeof action.value !== "string" || !decl.options.includes(action.value)) {
          return { nextValues: values, changed: [] };
        }
        target = action.value;
      } else if (decl.type === "number") {
        if (typeof action.value !== "number" || !Number.isFinite(action.value)) {
          return { nextValues: values, changed: [] };
        }
        let n = action.value;
        if (decl.min !== undefined && n < decl.min) n = decl.min;
        if (decl.max !== undefined && n > decl.max) n = decl.max;
        target = n;
      } else if (decl.type === "text") {
        if (typeof action.value !== "string") return { nextValues: values, changed: [] };
        target = action.value;
      } else if (decl.type === "flag") {
        if (typeof action.value !== "boolean") return { nextValues: values, changed: [] };
        target = action.value;
      } else {
        return { nextValues: values, changed: [] };
      }
      if (cur === target) return { nextValues: values, changed: [] };
      return {
        nextValues: { ...values, [action.key]: target },
        changed: [{ key: action.key, previous: cloneValue(cur) }],
      };
    }

    case "reset": {
      const targetDecls = action.keys
        ? action.keys
            .map((k) => declByKey.get(k))
            .filter((d): d is Spec["state"][number] => Boolean(d))
        : spec.state.filter((d) => !d.from);
      const nextValues = { ...values };
      const changed: UndoKeySnapshot[] = [];
      for (const decl of targetDecls) {
        const prev = values[decl.key] ?? (decl.initial as StateValue);
        const init = cloneValue(decl.initial as StateValue);
        if (JSON.stringify(prev) !== JSON.stringify(init)) {
          changed.push({ key: decl.key, previous: cloneValue(prev) });
          nextValues[decl.key] = init;
        }
      }
      if (changed.length === 0) return { nextValues: values, changed: [] };
      return { nextValues, changed };
    }

    case "pushSeries": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "series") return { nextValues: values, changed: [] };
      let numVal: number | null = null;
      if (typeof action.value === "number") {
        numVal = Number.isFinite(action.value) ? action.value : null;
      } else {
        const direct = values[action.value];
        if (typeof direct === "number" && Number.isFinite(direct)) {
          numVal = direct;
        } else {
          const derived = evaluateDerived(spec, values);
          const dv = derived[action.value];
          if (typeof dv === "number" && Number.isFinite(dv)) numVal = dv;
        }
      }
      if (numVal === null) return { nextValues: values, changed: [] };
      const cur = Array.isArray(values[action.key])
        ? (values[action.key] as number[])
        : [...decl.initial];
      const maxLen = Math.max(2, Math.min(60, action.maxLength ?? 14));
      const appended = [...cur, numVal];
      const trimmed = appended.length > maxLen ? appended.slice(appended.length - maxLen) : appended;
      return {
        nextValues: { ...values, [action.key]: trimmed },
        changed: [{ key: action.key, previous: cloneValue(cur) }],
      };
    }
  }
}

/**
 * Applies an action to a WidgetState immutably.
 * Non-mutating or invalid actions return the state unchanged.
 */
export function applyAction(
  spec: Spec,
  state: WidgetState,
  action: WidgetAction
): WidgetState {
  const declByKey = new Map(spec.state.map((d) => [d.key, d]));

  switch (action.type) {
    case "increment":
    case "toggleItem":
    case "toggleFlag":
    case "cycle":
    case "set":
    case "reset":
    case "pushSeries": {
      const res = applyLeafToValues(spec, declByKey, state.values, action);
      if (res.changed.length === 0) return state;
      const entry =
        res.changed.length === 1
          ? { key: res.changed[0].key, previous: res.changed[0].previous }
          : { batch: res.changed };
      return {
        values: res.nextValues,
        undo: pushUndoEntry(state.undo, entry),
      };
    }

    case "batch": {
      let curValues = state.values;
      const firstSnapshotByKey = new Map<string, StateValue>();
      for (const step of action.actions) {
        const res = applyLeafToValues(spec, declByKey, curValues, step);
        for (const c of res.changed) {
          if (!firstSnapshotByKey.has(c.key)) {
            firstSnapshotByKey.set(c.key, c.previous);
          }
        }
        curValues = res.nextValues;
      }
      if (firstSnapshotByKey.size === 0) return state;
      const batchSnaps: UndoKeySnapshot[] = Array.from(firstSnapshotByKey.entries()).map(
        ([key, previous]) => ({ key, previous })
      );
      const entry =
        batchSnaps.length === 1
          ? { key: batchSnaps[0].key, previous: batchSnaps[0].previous }
          : { batch: batchSnaps };
      return {
        values: curValues,
        undo: pushUndoEntry(state.undo, entry),
      };
    }

    case "undo": {
      if (state.undo.length === 0) return state;
      const last = state.undo[state.undo.length - 1];
      const nextValues = { ...state.values };
      if (last.batch && last.batch.length > 0) {
        for (const item of last.batch) {
          nextValues[item.key] = cloneValue(item.previous);
        }
      } else if (typeof last.key === "string" && last.previous !== undefined) {
        nextValues[last.key] = cloneValue(last.previous);
      }
      return {
        values: nextValues,
        undo: state.undo.slice(0, -1),
      };
    }

    case "openURL":
    case "refresh":
    case "askAI":
    case "confirmWrite":
      return state;
  }
}
