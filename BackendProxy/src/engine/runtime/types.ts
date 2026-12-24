import type { ChecklistItem, Spec } from "../schema";

export type StateValue =
  | number
  | string
  | boolean
  | null
  | string[]
  | number[]
  | ChecklistItem[];

export type UndoEntry = {
  key: string;
  previous: StateValue;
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
