"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { APP_STORE_URL } from "@/data/content";
import {
  CountdownWidget,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "./widgets";

type PresetId = "water" | "countdown" | "pickleball" | "meeting";
type Surface = "default" | "dark" | "tinted";
type SizeKey = "small" | "medium" | "large";

interface Preset {
  id: PresetId;
  chip: string;
  prompt: string;
  title: string;
  assistantReply: string;
  defaultSize: SizeKey;
  defaultSurface: Surface;
  hint: string;
}

const PRESETS: Preset[] = [
  {
    id: "water",
    chip: "Hydration",
    prompt: "Daily water tracker with a ring and +1 button",
    title: "Daily Hydration",
    assistantReply:
      "Done! Tap +1 right on the widget — your ring and remaining cups update automatically.",
    defaultSize: "medium",
    defaultSurface: "default",
    hint: "Try tapping +1 cup below",
  },
  {
    id: "countdown",
    chip: "Countdown",
    prompt: "Launch countdown with a 3-item checklist",
    title: "Launch Countdown",
    assistantReply:
      "Ready! Check off QA, Pricing page, or Press kit and watch the tasks-left count update live.",
    defaultSize: "medium",
    defaultSurface: "default",
    hint: "Try tapping a checklist item",
  },
  {
    id: "pickleball",
    chip: "Scoreboard",
    prompt: "Pickleball scoreboard with Wins, Losses & Undo",
    title: "Pickleball Score",
    assistantReply:
      "All set! Tap Wins or Losses to keep score, and hit Undo anytime.",
    defaultSize: "medium",
    defaultSurface: "default",
    hint: "Try tapping Wins or Losses",
  },
  {
    id: "meeting",
    chip: "Meeting",
    prompt: "Next meeting brief with prep notes and Join",
    title: "Meeting Prep",
    assistantReply:
      "Built! Reads Apple Calendar privately on your iPhone with a safe Join button.",
    defaultSize: "medium",
    defaultSurface: "default",
    hint: "Fits Small, Medium, or Large",
  },
];

const BUILD_STEPS = [
  "Designing layout…",
  "Tuning colors & spacing…",
  "Checking readability & safety…",
];

function RenderPresetWidget({ id, surface }: { id: PresetId; surface: Surface }) {
  switch (id) {
    case "water":
      return <WaterWidget surface={surface} />;
    case "countdown":
      return <CountdownWidget surface={surface} />;
    case "pickleball":
      return <PickleballWidget surface={surface} />;
    case "meeting":
      return <MeetingWidget surface={surface} />;
  }
}

export function StudioDemo() {
  const [selected, setSelected] = useState<PresetId>("water");
  const [size, setSize] = useState<SizeKey>("medium");
  const [surface, setSurface] = useState<Surface>("default");
  const [buildPhase, setBuildPhase] = useState<number>(3); // 0..2 = building, 3 = done
  const [tweakNote, setTweakNote] = useState<string | null>(null);
  const timerRef = useRef<number[]>([]);

  const preset = PRESETS.find((p) => p.id === selected) ?? PRESETS[0];

  const clearTimers = () => {
    timerRef.current.forEach((t) => window.clearTimeout(t));
    timerRef.current = [];
  };

  useEffect(() => () => clearTimers(), []);

  const runPreset = (next: Preset) => {
    clearTimers();
    setSelected(next.id);
    setSize(next.defaultSize);
    setSurface(next.defaultSurface);
    setTweakNote(null);
    setBuildPhase(0);
    timerRef.current.push(window.setTimeout(() => setBuildPhase(1), 280));
    timerRef.current.push(window.setTimeout(() => setBuildPhase(2), 560));
    timerRef.current.push(window.setTimeout(() => setBuildPhase(3), 860));
  };

  const applyTweak = (label: string, fn: () => void) => {
    fn();
    setTweakNote(`Applied “${label}” — preview updated live.`);
  };

  const sizeFrameClass =
    size === "small"
      ? "mx-auto max-w-[260px]"
      : size === "large"
        ? "mx-auto max-w-[460px] py-3"
        : "mx-auto max-w-[390px]";

  return (
    <div className="mx-auto w-full max-w-4xl">
      {/* Preset prompt bar */}
      <div className="mb-4 flex flex-wrap items-center justify-center gap-2">
        <span className="mr-1 font-mono text-[11px] font-bold tracking-wider text-muted">
          PICK A PROMPT:
        </span>
        {PRESETS.map((p) => {
          const active = p.id === selected;
          return (
            <button
              key={p.id}
              type="button"
              onClick={() => runPreset(p)}
              aria-pressed={active}
              className={`min-h-10 rounded-full px-4 text-sm font-semibold transition ${
                active
                  ? "bg-accent text-white shadow-sm"
                  : "border border-border bg-surface text-foreground hover:border-accent/50"
              }`}
            >
              {p.chip}
            </button>
          );
        })}
      </div>

      {/* Modern 4-tab iOS Studio frame */}
      <div className="overflow-hidden rounded-[32px] border border-border bg-surface shadow-[0_32px_80px_rgba(15,23,42,0.22)]">
        {/* Top Studio Header */}
        <div className="flex items-center justify-between border-b border-border px-5 py-3.5">
          <div className="flex items-center gap-2.5">
            <span className="inline-flex h-8 w-8 items-center justify-center rounded-xl bg-accent-soft text-sm font-bold text-accent-text">
              ✦
            </span>
            <div>
              <p className="text-sm font-bold leading-tight text-foreground">{preset.title}</p>
              <p className="text-[11px] text-muted">Interactive Studio preview · no sign-in needed</p>
            </div>
          </div>
        </div>

        {/* Conversation + Live Widget */}
        <div className="space-y-4 bg-background p-5 sm:p-7">
          {/* User prompt bubble */}
          <div className="ml-auto w-fit max-w-[85%] rounded-[20px] rounded-br-md bg-accent px-4 py-2.5 text-sm font-medium text-white shadow-sm">
            “{preset.prompt}”
          </div>

          {/* Building animation OR live interactive widget */}
          {buildPhase < 3 ? (
            <div className="rounded-[24px] border border-border bg-surface p-6">
              <ul className="space-y-2.5 text-sm">
                {BUILD_STEPS.map((step, i) => {
                  const done = i < buildPhase;
                  const current = i === buildPhase;
                  return (
                    <li key={step} className="flex items-center gap-2.5">
                      <span
                        className={`inline-flex h-5 w-5 items-center justify-center rounded-full text-xs font-bold ${
                          done
                            ? "bg-success-soft text-success"
                            : current
                              ? "bg-accent-soft text-accent-text"
                              : "bg-surface-2 text-muted"
                        }`}
                        aria-hidden="true"
                      >
                        {done ? "✓" : current ? "◌" : "·"}
                      </span>
                      <span className={done ? "font-semibold text-success" : current ? "font-semibold text-foreground" : "text-muted"}>
                        {step}
                      </span>
                    </li>
                  );
                })}
              </ul>
            </div>
          ) : (
            <div className="rounded-[26px] border border-border bg-surface p-4 shadow-sm sm:p-5">
              {/* Size + Surface controls */}
              <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
                <div className="inline-flex rounded-full border border-border bg-surface-2 p-1" role="group" aria-label="Widget size">
                  {(["small", "medium", "large"] as SizeKey[]).map((s) => (
                    <button
                      key={s}
                      type="button"
                      onClick={() => setSize(s)}
                      aria-pressed={size === s}
                      className={`min-h-8 rounded-full px-3 text-xs font-bold transition ${
                        size === s ? "bg-accent text-white shadow-sm" : "text-muted hover:text-foreground"
                      }`}
                    >
                      {s === "small" ? "S" : s === "medium" ? "M" : "L"}
                    </button>
                  ))}
                </div>

                <div className="inline-flex rounded-full border border-border bg-surface-2 p-1" role="group" aria-label="Widget look">
                  {(
                    [
                      ["default", "Light"],
                      ["dark", "Dark"],
                      ["tinted", "Tinted"],
                    ] as [Surface, string][]
                  ).map(([key, label]) => (
                    <button
                      key={key}
                      type="button"
                      onClick={() => setSurface(key)}
                      aria-pressed={surface === key}
                      className={`min-h-8 rounded-full px-3 text-xs font-bold transition ${
                        surface === key ? "bg-ink text-white shadow-sm" : "text-muted hover:text-foreground"
                      }`}
                    >
                      {label}
                    </button>
                  ))}
                </div>
              </div>

              {/* Actual live interactive widget */}
              <div className={`transition-all duration-200 ${sizeFrameClass}`}>
                <RenderPresetWidget id={preset.id} surface={surface} />
              </div>

              <div className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t border-border pt-3 text-xs">
                <span className="font-semibold text-accent-text">● {preset.hint}</span>
                <span className="text-muted">
                  Preview: {size.charAt(0).toUpperCase() + size.slice(1)} ·{" "}
                  {surface === "default" ? "Light" : surface === "dark" ? "Dark" : "Tinted"}
                </span>
              </div>
            </div>
          )}

          {/* Assistant reply */}
          {buildPhase === 3 && (
            <div className="w-fit max-w-[88%] rounded-[20px] rounded-bl-md border border-border bg-surface px-4 py-2.5 text-sm leading-relaxed text-foreground shadow-sm">
              {tweakNote ?? preset.assistantReply}
            </div>
          )}

          {/* Quick tweak chips */}
          <div className="flex flex-wrap gap-2 pt-1">
            <button
              type="button"
              onClick={() => applyTweak("Midnight look", () => setSurface("dark"))}
              className="min-h-9 rounded-full border border-border bg-surface px-3.5 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Midnight look
            </button>
            <button
              type="button"
              onClick={() => applyTweak("Tinted wash", () => setSurface("tinted"))}
              className="min-h-9 rounded-full border border-border bg-surface px-3.5 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Tinted wash
            </button>
            <button
              type="button"
              onClick={() => applyTweak("Light look", () => setSurface("default"))}
              className="min-h-9 rounded-full border border-border bg-surface px-3.5 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Light look
            </button>
            <button
              type="button"
              onClick={() => applyTweak("Large size", () => setSize("large"))}
              className="min-h-9 rounded-full border border-border bg-surface px-3.5 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Try Large size
            </button>
            <button
              type="button"
              onClick={() => applyTweak("Small size", () => setSize("small"))}
              className="min-h-9 rounded-full border border-border bg-surface px-3.5 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Try Small size
            </button>
          </div>

          {/* Composer + Paste link pill */}
          <div className="flex flex-wrap items-center justify-between gap-2 pt-1">
            <div className="flex min-w-[220px] flex-1 items-center gap-2 rounded-full border border-border bg-surface py-1.5 pl-4 pr-1.5 shadow-sm">
              <span className="flex-1 truncate text-sm text-muted">
                Pick a preset above — or type anything in the iOS app…
              </span>
              <a
                href={APP_STORE_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="inline-flex h-9 shrink-0 items-center justify-center rounded-full bg-accent px-4 text-xs font-bold text-white transition hover:bg-accent-hover"
              >
                Open in App →
              </a>
            </div>
            <Link
              href="/plugins/"
              className="inline-flex h-10 items-center rounded-full border border-border bg-surface px-4 text-xs font-semibold text-foreground transition hover:border-accent/50"
            >
              Paste link from chat
            </Link>
          </div>
        </div>
      </div>

      <p className="mt-5 text-center text-xs font-medium text-white/90">
        Simulated interactive preview — zero sign-in required. Build unlimited custom widgets on iPhone.
      </p>
    </div>
  );
}
