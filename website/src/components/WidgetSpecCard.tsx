"use client";

import { useEffect, useRef, useState } from "react";
import { createWidgetInstance, type WidgetInstance, type WidgetPayload } from "@/lib/widgetEngine";
import { WIDGET_THEMES } from "@/lib/widgetThemes";

export type WidgetFamily = "small" | "medium" | "large";

export function WidgetSpecCard({
  payload,
  family,
  maxHeight = 220,
  maxSmallScale = 1.25,
  showSizeSwitcher = false,
  className = "",
}: {
  payload: WidgetPayload;
  family?: WidgetFamily;
  maxHeight?: number;
  maxSmallScale?: number;
  showSizeSwitcher?: boolean;
  className?: string;
}) {
  const initialFamily: WidgetFamily =
    family ??
    (payload.spec?.preferredFamily === "small" || payload.spec?.preferredFamily === "large"
      ? (payload.spec.preferredFamily as WidgetFamily)
      : "medium");

  const [selectedFamily, setSelectedFamily] = useState<WidgetFamily>(initialFamily);
  const activeFamily: WidgetFamily = showSizeSwitcher ? selectedFamily : (family ?? selectedFamily);
  const mountRef = useRef<HTMLDivElement | null>(null);
  const instRef = useRef<WidgetInstance | null>(null);

  useEffect(() => {
    const el = mountRef.current;
    if (!el) return;
    const inst = createWidgetInstance({
      mount: el,
      themes: WIDGET_THEMES as unknown as Record<string, unknown>,
      payload,
      family: activeFamily,
      maxHeight: showSizeSwitcher ? 360 : maxHeight,
      maxSmallScale: showSizeSwitcher ? 1.55 : maxSmallScale,
    });
    instRef.current = inst;
    return () => {
      inst.destroy();
      instRef.current = null;
    };
    // Rebuild cleanly when template payload changes
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [payload.id, maxHeight, maxSmallScale, showSizeSwitcher]);

  useEffect(() => {
    instRef.current?.setFamily(activeFamily);
  }, [activeFamily]);

  return (
    <div className={`w-full ${className}`}>
      {showSizeSwitcher && (
        <div className="mb-4 flex items-center justify-between gap-3">
          <span className="font-mono text-[11px] font-bold tracking-wider text-muted">
            {activeFamily === "small"
              ? "SMALL · 158×158"
              : activeFamily === "large"
                ? "LARGE · 338×345"
                : "MEDIUM · 338×158"}
          </span>
          <div
            className="inline-flex rounded-full border border-border bg-surface-2 p-1"
            role="tablist"
            aria-label="Widget size"
          >
            {(["small", "medium", "large"] as WidgetFamily[]).map((f) => (
              <button
                key={f}
                type="button"
                role="tab"
                aria-selected={activeFamily === f}
                onClick={() => setSelectedFamily(f)}
                className={`min-h-8 rounded-full px-3.5 text-xs font-bold transition ${
                  activeFamily === f
                    ? "bg-accent text-white shadow-sm"
                    : "text-muted hover:text-foreground"
                }`}
              >
                {f === "small" ? "S" : f === "medium" ? "M" : "L"}
              </button>
            ))}
          </div>
        </div>
      )}
      <div
        ref={mountRef}
        className="flex w-full items-center justify-center overflow-hidden"
        style={{
          minHeight: showSizeSwitcher
            ? activeFamily === "large"
              ? 280
              : 175
            : activeFamily === "small"
              ? 168
              : activeFamily === "large"
                ? 220
                : 152,
        }}
      />
    </div>
  );
}
