export interface WidgetPayload {
  id?: string;
  title?: string;
  spec: Record<string, unknown>;
  state?: Record<string, unknown>;
}

export interface WidgetInstance {
  setPayload: (payload: WidgetPayload) => void;
  setFamily: (family: "small" | "medium" | "large") => void;
  applyScale: () => void;
  getState: () => { values: Record<string, unknown>; undo: Array<{ key: string; previous: unknown }> };
  destroy: () => void;
}

export interface WidgetRenderInfo {
  family: "small" | "medium" | "large";
  themeLabel: string;
  ref: { w: number; h: number; label: string };
}

export const REF_SIZES: Record<"small" | "medium" | "large", { w: number; h: number; label: string }>;
export const COLORS: Record<string, string>;
export const LIGHT_SAFE_COLORS: Record<string, string>;
export const FONTS: Record<string, string>;
export const ICONS: Record<string, { material: string; glyph: string }>;

export function cloneValue<T>(value: T): T;
export function initialState(spec: Record<string, unknown>): { values: Record<string, unknown>; undo: Array<{ key: string; previous: unknown }> };
export function reconcileState(spec: Record<string, unknown>, rawState?: Record<string, unknown>): { values: Record<string, unknown>; undo: Array<{ key: string; previous: unknown }> };
export function formatRuntimeNumber(n: number): string;
export function evaluateExpr(expr: unknown, scope: Record<string, unknown>, now?: Date): unknown;
export function evaluateDerived(spec: Record<string, unknown>, values: Record<string, unknown>, now?: Date): Record<string, unknown>;
export function formatValueForDisplay(value: unknown, declaredType?: string): string;
export function interpolate(text: string, values: Record<string, unknown>, derived?: Record<string, unknown>, stateTypes?: Record<string, string>): string;
export function applyAction(
  spec: Record<string, unknown>,
  state: { values: Record<string, unknown>; undo: Array<{ key: string; previous: unknown }> },
  action: Record<string, unknown>
): { values: Record<string, unknown>; undo: Array<{ key: string; previous: unknown }> };

export function createWidgetInstance(options: {
  mount: HTMLElement;
  themes: Record<string, unknown>;
  payload: WidgetPayload;
  family?: "small" | "medium" | "large";
  surface?: "default" | "dark" | "tinted";
  maxHeight?: number;
  maxSmallScale?: number;
  now?: Date;
  onRender?: (info: WidgetRenderInfo) => void;
}): WidgetInstance;
