export interface WidgetPayload {
  id?: string;
  title?: string;
  spec: Record<string, unknown>;
  initialSnapshot?: Record<string, unknown>;
}

export interface WidgetInstance {
  setPayload: (payload: WidgetPayload) => void;
  setFamily: (family: "small" | "medium" | "large") => void;
  applyScale: () => void;
  destroy: () => void;
}

export interface WidgetRenderInfo {
  family: "small" | "medium" | "large";
  themeLabel: string;
  ref: { w: number; h: number; label: string };
}

export const REF_SIZES: Record<"small" | "medium" | "large", { w: number; h: number; label: string }>;

export function createWidgetInstance(options: {
  mount: HTMLElement;
  themes: Record<string, unknown>;
  payload: WidgetPayload;
  family?: "small" | "medium" | "large";
  surface?: "default" | "tinted";
  maxHeight?: number;
  maxSmallScale?: number;
  onRender?: (info: WidgetRenderInfo) => void;
}): WidgetInstance;
