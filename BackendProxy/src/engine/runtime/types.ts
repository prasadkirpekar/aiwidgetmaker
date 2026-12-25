import type { ChecklistItem, Spec } from "../schema";

export type StateValue =
  | number
  | string
  | boolean
  | null
  | string[]
  | number[]
  | ChecklistItem[];

export type UndoKeySnapshot = {
  key: string;
  previous: StateValue;
};

export type UndoEntry = {
  key?: string;
  previous?: StateValue;
  batch?: UndoKeySnapshot[];
};

export type WidgetState = {
  values: Record<string, StateValue>;
  undo: UndoEntry[];
};

export function cloneValue(value: StateValue): StateValue {
  if (Array.isArray(value)) {
    return value.map((item) =>
      typeof item === "object" && item !== null ? { ...item } : item
    ) as StateValue;
  }
  return value;
}

export function initialState(spec: Spec): WidgetState {
  const values: Record<string, StateValue> = {};
  for (const decl of spec.state) {
    values[decl.key] = cloneValue(decl.initial as StateValue);
  }
  return { values, undo: [] };
}

/**
 * Reconciles an existing persisted/preview state against a new spec:
 * - Drops keys no longer in `spec.state`
 * - Keeps compatible existing values
 * - Initializes newly added or type-changed keys from `decl.initial`
 */
export function reconcileState(
  spec: Spec,
  existing?: Partial<WidgetState> | null
): WidgetState {
  const fresh = initialState(spec);
  if (!existing || !existing.values || typeof existing.values !== "object") {
    return fresh;
  }
  const values: Record<string, StateValue> = {};
  for (const decl of spec.state) {
    const prev = existing.values[decl.key];
    if (prev !== undefined && isValueCompatible(decl.type, prev, decl)) {
      values[decl.key] = cloneValue(prev);
    } else {
      values[decl.key] = fresh.values[decl.key];
    }
  }
  const validKeys = new Set(spec.state.map((d) => d.key));
  const undo = Array.isArray(existing.undo)
    ? existing.undo.filter((u) => {
        if (u.batch && Array.isArray(u.batch)) {
          return u.batch.length > 0 && u.batch.every((b) => validKeys.has(b.key));
        }
        return typeof u.key === "string" && validKeys.has(u.key);
      })
    : [];
  return { values, undo };
}

function isValueCompatible(
  type: Spec["state"][number]["type"],
  val: StateValue,
  decl: Spec["state"][number]
): boolean {
  switch (type) {
    case "number":
      return typeof val === "number" && Number.isFinite(val);
    case "text":
      return typeof val === "string";
    case "flag":
      return typeof val === "boolean";
    case "choice":
      return (
        typeof val === "string" &&
        decl.type === "choice" &&
        decl.options.includes(val)
      );
    case "date":
      return val === null || typeof val === "string";
    case "list":
      return Array.isArray(val) && val.every((x) => typeof x === "string");
    case "series":
      return Array.isArray(val) && val.every((x) => typeof x === "number" && Number.isFinite(x));
    case "checklist":
      return (
        Array.isArray(val) &&
        val.every(
          (x) =>
            typeof x === "object" &&
            x !== null &&
            "label" in x &&
            typeof (x as { label: unknown }).label === "string" &&
            "done" in x &&
            typeof (x as { done: unknown }).done === "boolean"
        )
      );
  }
}
