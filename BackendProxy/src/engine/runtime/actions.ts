import type { Spec, WidgetAction } from "../schema";
import { cloneValue, type StateValue, type WidgetState } from "./types";

const MAX_UNDO = 20;

function pushUndo(
  state: WidgetState,
  key: string,
  previous: StateValue,
  nextValues: Record<string, StateValue>
): WidgetState {
  const undo = [...state.undo, { key, previous: cloneValue(previous) }];
  if (undo.length > MAX_UNDO) undo.splice(0, undo.length - MAX_UNDO);
  return { values: nextValues, undo };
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
    case "increment": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "number") return state;
      const cur = state.values[action.key];
      const base = typeof cur === "number" && Number.isFinite(cur) ? cur : decl.initial;
      let next = base + action.step;
      if (action.wrap && decl.min !== undefined && decl.max !== undefined) {
        if (next > decl.max) next = decl.min;
        else if (next < decl.min) next = decl.max;
      } else {
        if (decl.min !== undefined && next < decl.min) next = decl.min;
        if (decl.max !== undefined && next > decl.max) next = decl.max;
      }
      if (next === base) return state;
      return pushUndo(state, action.key, base, {
        ...state.values,
        [action.key]: next,
      });
    }

    case "toggleItem": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "checklist") return state;
      const cur = state.values[action.key];
      if (!Array.isArray(cur) || action.index < 0 || action.index >= cur.length) {
        return state;
      }
      const nextList = (cur as Array<{ label: string; done: boolean }>).map((item, i) =>
        i === action.index ? { ...item, done: !item.done } : { ...item }
      );
      return pushUndo(state, action.key, cur, {
        ...state.values,
        [action.key]: nextList,
      });
    }

    case "toggleFlag": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "flag") return state;
      const cur = state.values[action.key];
      const base = typeof cur === "boolean" ? cur : decl.initial;
      return pushUndo(state, action.key, base, {
        ...state.values,
        [action.key]: !base,
      });
    }

    case "cycle": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "choice" || decl.options.length === 0) return state;
      const cur = state.values[action.key];
      const curStr = typeof cur === "string" ? cur : decl.initial;
      const idx = decl.options.indexOf(curStr);
      const next = decl.options[(idx + 1) % decl.options.length];
      return pushUndo(state, action.key, curStr, {
        ...state.values,
        [action.key]: next,
      });
    }

    case "set": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "choice") return state;
      if (!decl.options.includes(action.value)) return state;
      const cur = state.values[action.key];
      if (cur === action.value) return state;
      return pushUndo(state, action.key, cur ?? decl.initial, {
        ...state.values,
        [action.key]: action.value,
      });
    }

    case "undo": {
      if (state.undo.length === 0) return state;
      const last = state.undo[state.undo.length - 1];
      return {
        values: { ...state.values, [last.key]: cloneValue(last.previous) },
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
