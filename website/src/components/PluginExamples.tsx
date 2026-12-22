"use client";

import { useState } from "react";
import Link from "next/link";
import { CountdownWidget, PickleballWidget, WaterWidget } from "./widgets";
import { Sticker } from "./mosaic";

const EXAMPLES = [
  {
    id: "water",
    tag: "LIVE TRACKER",
    prompt: "Build me a daily hydration widget with a progress ring, remaining cups left, and +1 / Undo buttons for my iPhone Home Screen.",
    title: "Updates live on every tap",
    desc: "Try tapping +1 right here — in the app, your Home Screen updates instantly too.",
  },
  {
    id: "countdown",
    tag: "COUNTDOWN & LIST",
    prompt: "Create a launch countdown widget with a progress bar and a 3-item checklist (QA, Pricing page, Press kit) for my iPhone.",
    title: "Fits every size automatically",
    desc: "Try checking off an item — pick Small, Medium, or Large and it lays itself out cleanly.",
  },
  {
    id: "pickleball",
    tag: "SCOREBOARD",
    prompt: "Make a pickleball scoreboard widget in lime green with big Wins and Losses tap buttons plus an Undo pill.",
    title: "Looks native everywhere",
    desc: "Try tapping Wins or Losses — works in Light, Dark, and Tinted modes.",
  },
] as const;

export function PluginExamples() {
  const [copiedId, setCopiedId] = useState<string | null>(null);

  const copyPrompt = async (id: string, text: string) => {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      window.prompt("Copy this prompt:", text);
    }
    setCopiedId(id);
    window.setTimeout(() => setCopiedId((cur) => (cur === id ? null : cur)), 1800);
  };

  return (
    <div className="mt-8 grid gap-6 lg:grid-cols-3">
      {EXAMPLES.map((ex) => {
        const isCopied = copiedId === ex.id;
        return (
          <article
            key={ex.id}
            className="flex flex-col rounded-[28px] border border-border bg-surface p-5 shadow-sm sm:p-6"
          >
            <div className="flex items-center justify-between gap-2">
              <Sticker tone="blue">{ex.tag}</Sticker>
              <span className="font-mono text-[10px] font-bold text-muted">LIVE PREVIEW</span>
            </div>

            <div className="mt-4">
              {ex.id === "water" && <WaterWidget />}
              {ex.id === "countdown" && <CountdownWidget />}
              {ex.id === "pickleball" && <PickleballWidget />}
            </div>

            <p className="mt-4 text-sm font-bold text-foreground">{ex.title}</p>
            <p className="mt-1 text-xs leading-relaxed text-muted">{ex.desc}</p>

            <div className="mt-4 rounded-2xl border border-border bg-background p-3 text-xs leading-relaxed text-foreground/85">
              “{ex.prompt}”
            </div>

            <div className="mt-auto flex flex-wrap items-center gap-2 pt-4">
              <button
                type="button"
                onClick={() => copyPrompt(ex.id, ex.prompt)}
                className="inline-flex min-h-10 flex-1 items-center justify-center rounded-full bg-accent px-4 text-xs font-bold text-white transition hover:bg-accent-hover"
              >
                {isCopied ? "✓ Prompt copied!" : "Copy prompt"}
              </button>
              <Link
                href="/studio/"
                className="inline-flex min-h-10 items-center justify-center rounded-full border border-border bg-surface-2 px-4 text-xs font-semibold text-foreground transition hover:border-accent/50"
              >
                Try in Studio
              </Link>
            </div>
          </article>
        );
      })}
    </div>
  );
}
