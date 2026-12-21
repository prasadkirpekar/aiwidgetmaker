import type { Metadata } from "next";
import Link from "next/link";
import {
  CountdownWidget,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";

export const metadata: Metadata = {
  title: "Widget Studio",
  description:
    "The Unified Studio: describe a widget in plain English, watch it validate and render live, then tap it on your Home Screen.",
};

const SIDEBAR_ITEMS = [
  { badge: "24m", bg: "#1D4ED8", title: "Meeting Prep", sub: "Budget review" },
  { badge: "31d", bg: "#9F1239", title: "Launch Countdown", sub: "2 tasks left" },
  { badge: "4:2", bg: "#D9F99D", title: "Pickleball", sub: "67% won", darkText: true },
  { badge: "6/8", bg: "#2563EB", title: "Water Tracker", sub: "6 of 8 cups" },
];

function StudioWindow() {
  return (
    <div className="overflow-hidden rounded-[28px] border border-border bg-surface shadow-[0_32px_80px_rgba(15,23,42,0.22)]">
      <div className="flex items-center justify-between border-b border-border px-5 py-3.5">
        <div className="flex items-center gap-3">
          <span aria-hidden="true" className="text-lg leading-none">☰</span>
          <p className="text-sm font-bold">
            Meeting Prep <span className="font-normal text-muted">/ Editing in Studio</span>
          </p>
        </div>
        <div className="flex items-center gap-2">
          <span className="rounded-full bg-accent px-3.5 py-1.5 text-xs font-bold text-white">Add</span>
          <span aria-hidden="true" className="flex h-8 w-8 items-center justify-center rounded-full border border-border text-sm">⚙</span>
        </div>
      </div>

      <div className="grid sm:grid-cols-[210px_1fr]">
        <aside className="hidden border-r border-border p-4 sm:block" aria-hidden="true">
          <p className="rounded-xl bg-surface-2 px-3 py-2.5 text-[13px] text-muted">⌕ Search widgets…</p>
          <p className="mt-4 rounded-xl bg-accent-soft px-3 py-2 text-[13px] font-bold text-accent-text">＋ New Widget</p>
          <p className="mt-1 rounded-xl px-3 py-2 text-[13px] font-semibold">My Widgets</p>
          <p className="rounded-xl px-3 py-2 text-[13px] font-semibold">Template Gallery</p>
          <p className="mt-4 font-mono text-[10px] font-bold tracking-widest text-muted">MY WIDGETS</p>
          <ul className="mt-2 space-y-1">
            {SIDEBAR_ITEMS.map((w) => (
              <li key={w.title} className="flex items-center gap-2.5 rounded-xl px-2 py-1.5">
                <span
                  className="flex h-[34px] w-[34px] shrink-0 items-center justify-center rounded-[10px] text-[11px] font-extrabold text-white"
                  style={{ background: w.bg, color: w.darkText ? "#1A2E05" : undefined }}
                >
                  {w.badge}
                </span>
                <span className="min-w-0">
                  <span className="block truncate text-[13px] font-semibold leading-tight">{w.title}</span>
                  <span className="block truncate text-[11px] leading-tight text-muted">{w.sub}</span>
                </span>
              </li>
            ))}
          </ul>
          <p className="mt-4 border-t border-border pt-3 text-[13px] font-semibold text-muted">⚙ Settings</p>
        </aside>

        <div className="p-5">
          <div className="ml-auto w-fit max-w-[85%] rounded-[18px] rounded-br-md bg-accent px-4 py-2.5 text-sm text-white shadow-sm">
            Morning meeting brief with countdown and prep bullets
          </div>

          <div className="mt-4 rounded-2xl border border-border bg-background p-3.5">
            <div className="mb-3 flex flex-wrap items-center gap-1.5">
              {["S", "M", "L"].map((s) => (
                <span key={s} className={`rounded-full px-2.5 py-1 text-[11px] font-bold ${s === "M" ? "bg-accent text-white" : "bg-surface-2 text-muted"}`}>
                  {s}
                </span>
              ))}
              <span className="mx-1 text-border">|</span>
              {["Light", "Dark", "Tinted"].map((s) => (
                <span key={s} className={`rounded-full px-2.5 py-1 text-[11px] font-bold ${s === "Light" ? "bg-ink text-white" : "bg-surface-2 text-muted"}`}>
                  {s}
                </span>
              ))}
            </div>
            <MeetingWidget interactive={false} className="shadow-none" />
            <div className="mt-3 flex flex-wrap gap-1.5">
              <Sticker tone="blue">FREE · LOCAL ✓</Sticker>
              <Sticker>LOCAL STORAGE ✓</Sticker>
              <Sticker>APPINTENT BUTTONS ✓</Sticker>
              <Sticker>REMOTE MCP ✓</Sticker>
            </div>
            <div className="mt-3.5 flex gap-2">
              <span className="rounded-full bg-accent px-4 py-2 text-xs font-bold text-white">Add to Home</span>
              <span className="rounded-full border border-border bg-surface px-4 py-2 text-xs font-bold text-accent-text">Ask Widget</span>
            </div>
          </div>

          <ul className="mt-4 space-y-1.5 rounded-2xl border border-border bg-surface p-3.5 text-[13px]">
            {["Synthesizing layout nodes…", "Validating WidgetKit JSON schema", "Checking permissions & Remote MCP scope"].map(
              (s, i) => (
                <li key={s} className="flex items-center gap-2">
                  <span className={i < 2 ? "text-success" : "text-accent-text"} aria-hidden="true">
                    {i < 2 ? "✓" : "◌"}
                  </span>
                  <span className={i < 2 ? "font-semibold text-success" : "text-muted"}>{s}</span>
                </li>
              )
            )}
          </ul>

          <div className="mt-4 flex flex-wrap gap-1.5">
            {["Larger text", "Add progress bar", "Connect Reminders", "Connect Remote MCP", "Change palette"].map((c) => (
              <span key={c} className="rounded-full border border-border bg-surface px-3 py-1.5 text-xs font-semibold text-muted">
                {c}
              </span>
            ))}
          </div>
          <div className="mt-3 flex items-center gap-2 rounded-full border border-border bg-surface py-1.5 pl-4 pr-1.5 shadow-sm">
            <span className="flex-1 text-sm text-muted">Describe your widget…</span>
            <span aria-hidden="true" className="flex h-10 w-10 items-center justify-center rounded-full bg-accent text-white">↑</span>
          </div>
          <p className="mt-2 text-right font-mono text-[10px] tracking-wide text-muted">
            LOCAL BUILDER FREE · BYOK $0 FEE
          </p>
        </div>
      </div>
    </div>
  );
}

export default function StudioPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "STUDIO" }]} />
        <div className="mt-8">
          <PageTitle
            title="What should we"
            highlight="build?"
            sub="Describe any widget built from native SwiftUI components — live, fast, and interactive. Edit it in the same conversation."
          />
        </div>
        {/* triptych starters under the headline */}
        <div className="relative mt-10 hidden h-64 sm:block" aria-hidden="true">
          <div className="absolute left-[2%] top-2 w-44 -rotate-6">
            <CountdownWidget interactive={false} className="p-3 shadow-md [&_p]:hidden" />
          </div>
          <div className="absolute left-[30%] top-0 w-52 rotate-1">
            <MeetingWidget interactive={false} className="p-3 shadow-md" />
          </div>
          <div className="absolute right-[4%] top-7 w-44 rotate-6">
            <PickleballWidget interactive={false} className="p-3 shadow-md" />
          </div>
        </div>
      </MosaicStrip>

      {/* Studio window breaking over a cobalt band */}
      <section className="relative">
        <div className="absolute inset-x-0 bottom-0 top-1/2 bg-cobalt" aria-hidden="true" />
        <div className="relative mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
          <StudioWindow />
          <p className="mt-6 text-center font-mono text-[11px] font-bold tracking-widest text-white/85">
            ↑ THE REAL STUDIO SHAPE — CHATGPT-STYLE SIDEBAR, FLUSH CHAT DOCK, NO TAB BAR
          </p>
        </div>
      </section>

      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="01" title="Start from a sentence" />
        <div className="mt-10 grid gap-8 lg:grid-cols-12">
          <div className="grid gap-5 sm:grid-cols-2 lg:col-span-7">
            <div className="-rotate-1"><WaterWidget /></div>
            <div className="rotate-1 sm:translate-y-6"><PickleballWidget /></div>
            <div className="rotate-1"><CountdownWidget /></div>
            <div className="-rotate-1 sm:translate-y-6"><MeetingWidget /></div>
          </div>
          <div className="space-y-6 lg:col-span-5">
            {[
              {
                n: "1.1",
                t: "Validated before render",
                b: "Every AI response is checked against the WidgetSpec schema — depth, node count, minimum type size, HTTPS allowlists — with one automatic repair retry before anything reaches your Home Screen.",
              },
              {
                n: "1.2",
                t: "Edit in place, live preview",
                b: "Refine with quick chips (Larger text, Connect Reminders, Change palette) or just say what to change. Sizes and Light/Dark/Tinted surfaces preview instantly in the thread.",
              },
              {
                n: "1.3",
                t: "Ask the widget anything",
                b: "Summarise risks, draft an update, prep questions — scoped Ask AI runs against that widget's own snapshot, with your consent, direct to your provider in BYOK mode.",
              },
            ].map((c) => (
              <div key={c.n} className="border-t border-border pt-5">
                <p className="font-mono text-xs font-bold text-accent-text">{c.n}</p>
                <h3 className="mt-1 text-xl font-bold tracking-tight">{c.t}</h3>
                <p className="mt-1.5 text-[15px] leading-relaxed text-muted">{c.b}</p>
              </div>
            ))}
            <div className="flex flex-wrap gap-3 pt-2">
              <PrimaryPill href="/gallery/">Browse offline templates →</PrimaryPill>
              <PrimaryPill href="/download/" className="bg-ink hover:bg-black">
                Get the app
              </PrimaryPill>
            </div>
            <p className="text-sm text-muted">
              Prefer to skip the prompt?{" "}
              <Link href="/gallery/water-tracker/" className="font-semibold text-accent-text hover:underline">
                Use a template instead →
              </Link>
            </p>
          </div>
        </div>
      </section>
    </main>
  );
}
