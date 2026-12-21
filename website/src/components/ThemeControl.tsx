"use client";

import { useEffect, useSyncExternalStore } from "react";

type Mode = "system" | "light" | "dark";
const STORAGE_KEY = "aiwm-theme-mode";
const EVENT_NAME = "aiwm-theme-change";

function apply(mode: Mode) {
  const root = document.documentElement;
  const isDark =
    mode === "dark" ||
    (mode === "system" && window.matchMedia("(prefers-color-scheme: dark)").matches);
  root.dataset.theme = isDark ? "dark" : "light";
  root.dataset.appearance = mode;
}

function subscribe(onChange: () => void) {
  window.addEventListener("storage", onChange);
  window.addEventListener(EVENT_NAME, onChange);
  return () => {
    window.removeEventListener("storage", onChange);
    window.removeEventListener(EVENT_NAME, onChange);
  };
}

function getSnapshot(): Mode {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw === "light" || raw === "dark" || raw === "system") return raw;
  } catch {
    /* storage unavailable */
  }
  return "system";
}

function getServerSnapshot(): Mode {
  return "system";
}

export function ThemeControl() {
  const mode = useSyncExternalStore(subscribe, getSnapshot, getServerSnapshot);

  /* Follow OS changes while in System mode (external sync, no state). */
  useEffect(() => {
    const mq = window.matchMedia("(prefers-color-scheme: dark)");
    const onChange = () => {
      if (document.documentElement.dataset.appearance === "system") apply("system");
    };
    mq.addEventListener("change", onChange);
    return () => mq.removeEventListener("change", onChange);
  }, []);

  function choose(next: Mode) {
    apply(next);
    try {
      localStorage.setItem(STORAGE_KEY, next);
    } catch {
      /* non-fatal */
    }
    window.dispatchEvent(new Event(EVENT_NAME));
  }

  const options: { key: Mode; label: string }[] = [
    { key: "system", label: "System" },
    { key: "light", label: "Light" },
    { key: "dark", label: "Dark" },
  ];

  return (
    <div>
      <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-white/50">APPEARANCE</p>
      <div className="mt-2 inline-flex rounded-full border border-white/15 bg-white/5 p-1" role="group" aria-label="Appearance">
        {options.map((o) => (
          <button
            key={o.key}
            type="button"
            onClick={() => choose(o.key)}
            aria-pressed={mode === o.key}
            className={`min-h-9 rounded-full px-4 text-sm font-semibold transition ${
              mode === o.key ? "bg-white text-ink" : "text-white/70 hover:text-white"
            }`}
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}
