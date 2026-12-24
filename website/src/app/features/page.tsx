import type { Metadata } from "next";
import Link from "next/link";
import {
  CountdownWidget,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";
import { SurfaceSwitcher } from "@/components/interactive";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Features for Custom iPhone Widgets",
  description:
    "Explore native custom widgets for iPhone Home Screen & Lock Screen: built-in AI, BYOK, 142 templates, ChatGPT & Claude import, and live taps.",
  path: "/features/",
});

const ROWS = [
  {
    n: "01",
    title: "WidgetKit Native — every corner of iOS",
    body: "Small (2×2), Medium (4×2), and Large (4×4) on iPhone & iPad, plus Lock Screen circular, rectangular, and inline accessories and StandBy. Preview each design in Light, Dark, or Tinted before you pin it.",
    href: "/widgets/",
    cta: "Widget sizes & guide →",
  },
  {
    n: "02",
    title: "Widget AI or Keychain-First BYOK",
    body: "Use built-in Widget AI with zero setup (9 free starter credits via anonymous Sign in with Apple; optional non-expiring packs of 60 / 240 / 800 credits), or store your own OpenAI, Anthropic, or Google Gemini key strictly in your iOS Keychain. Keys never touch our servers, provider calls go directly from your iPhone, and widget structure checks never store BYOK prompts or outputs.",
    href: "/byok/",
    cta: "BYOK providers →",
  },
  {
    n: "03",
    title: "Live Data Sources — private by architecture",
    body: "Apple Calendar & Reminders (on-device read-only), Open-Meteo Weather (by city or place, no GPS needed), custom REST APIs & RSS feeds (tokens in Keychain), read-only Remote MCP tools, and Apple Shortcuts data pushes are live today. Apple HealthKit is on our roadmap.",
    href: "/data-sources/",
    cta: "Data sources & MCP →",
  },
  {
    n: "04",
    title: "Tap right from your Home Screen",
    body: "Increment hydration counters, record pickleball wins, toggle launch tasks, or undo a tap — directly from your Home Screen, updated instantly by the widget extension.",
    href: "/gallery/",
    cta: "Try a template →",
  },
  {
    n: "05",
    title: "Offline Ready — 140+ curated templates",
    body: "Build widgets offline with the Local Builder and 140+ ready-to-customise templates. No key, no account, no network required — templates render with pre-compiled SwiftUI components, never downloaded code.",
    href: "/gallery/",
    cta: "Browse templates →",
  },
  {
    n: "06",
    title: "ChatGPT Plugins, Claude Connectors & Gemini",
    body: "Design widgets in chat, preview them live, and tap once to save to your iPhone. Every design adjusts cleanly to Small, Medium, or Large and updates live when you tap.",
    href: "/plugins/",
    cta: "Connect your assistant →",
  },
];

export default function FeaturesPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "FEATURES" }]} />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="Built for iOS"
              highlight="reality."
              sub="Respects Apple's WidgetKit budgets, Keychain security, and on-device privacy — the constraints most widget builders quietly promise away."
            />
          </div>
          <div className="hidden lg:col-span-5 lg:block">
            <MeetingWidget />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="01" title="The feature set, numbered" />
        <div className="mt-10">
          {ROWS.map((row, i) => (
            <div
              key={row.n}
              className={`grid gap-6 border-t border-border py-10 lg:grid-cols-12 ${
                i % 2 === 1 ? "lg:[&>*:first-child]:order-2" : ""
              }`}
            >
              <div className="lg:col-span-7">
                <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">
                  {row.n}
                </p>
                <h2 className="mt-3 text-2xl font-bold tracking-tight sm:text-3xl">{row.title}</h2>
                <p className="mt-3 max-w-xl text-[15px] leading-relaxed text-muted">{row.body}</p>
                <Link href={row.href} className="mt-4 inline-block text-sm font-bold text-accent-text hover:underline">
                  {row.cta}
                </Link>
              </div>
              <div className="lg:col-span-5">
                {row.n === "01" && (
                  <div className="">
                    <CountdownWidget interactive={false} />
                    <div className="mt-3 flex flex-wrap gap-2">
                      <Sticker>SMALL 2×2</Sticker>
                      <Sticker>MEDIUM 4×2</Sticker>
                      <Sticker>LARGE 4×4</Sticker>
                      <Sticker tone="blue">LOCK SCREEN</Sticker>
                    </div>
                  </div>
                )}
                {row.n === "02" && (
                  <div className="space-y-2.5">
                    {["OpenAI", "Anthropic", "Google Gemini"].map((p) => (
                      <div
                        key={p}
                        className="flex items-center justify-between rounded-full border border-border bg-surface px-5 py-3 shadow-sm"
                      >
                        <span className="font-semibold">{p}</span>
                        <span className="font-mono text-[11px] font-bold tracking-wider text-success">
                          ● KEYCHAIN ONLY
                        </span>
                      </div>
                    ))}
                  </div>
                )}
                {row.n === "03" && <MeetingWidget />}
                {row.n === "04" && (
                  <div className="">
                    <PickleballWidget />
                  </div>
                )}
                {row.n === "05" && <WaterWidget />}
                {row.n === "06" && (
                  <div className="space-y-2.5">
                    {[
                      { name: "ChatGPT", label: "PLUGIN" },
                      { name: "Claude", label: "CONNECTOR" },
                      { name: "Google Gemini", label: "CUSTOM MCP & CLI" },
                    ].map((a) => (
                      <div
                        key={a.name}
                        className="flex items-center justify-between rounded-full border border-border bg-surface px-5 py-3 shadow-sm"
                      >
                        <span className="font-semibold">{a.name}</span>
                        <span className="font-mono text-[11px] font-bold tracking-wider text-accent-text">
                          ● {a.label}
                        </span>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* 07 Appearance — live surface switcher */}
      <section className="mx-auto w-full max-w-6xl px-4 pb-4 sm:px-6" id="appearance">
        <ChapterLabel index="07" title="Appearance — System, Light, Dark & Tinted" />
        <p className="mt-4 max-w-xl text-[15px] leading-relaxed text-muted">
          The app follows your OS by default (System | Light | Dark in Settings). Widgets
          keep their brand identity in every surface — try it:
        </p>
        <div className="mt-8">
          <SurfaceSwitcher />
        </div>
      </section>

      {/* Honest-by-design cobalt band */}
      <section className="mt-20 bg-cobalt text-white">
        <div className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
          <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-white/70">
            HONEST BY DESIGN
          </p>
          <h2 className="mt-3 max-w-2xl text-3xl font-black tracking-[-0.02em] sm:text-4xl">
            Refresh cadences iOS actually honours.
          </h2>
          <div className="mt-10 grid gap-4 sm:grid-cols-3">
            {[
              ["Auto (iOS)", "~30–60 min, system-scheduled within WidgetKit budgets."],
              ["Hourly", "A 60-minute policy — the fastest honest promise we can make."],
              ["Manual / Tap", "Updates when you tap, or when you open the app. 0 cloud calls."],
            ].map(([t, b]) => (
              <div key={t} className="rounded-[24px] bg-white/12 p-6 backdrop-blur">
                <h3 className="text-lg font-bold">{t}</h3>
                <p className="mt-2 text-sm leading-relaxed text-white/85">{b}</p>
              </div>
            ))}
          </div>
          <p className="mt-6 max-w-2xl text-sm leading-relaxed text-white/80">
            And no fake “Pin to Home Screen” switch: iOS gives apps no API to place widgets
            for you, so we show you the 30-second picker guide instead — and detect placement
            read-only to badge widgets already on your Home Screen.
          </p>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <div className="flex flex-wrap items-center justify-between gap-6 rounded-[28px] border border-border bg-surface p-8 shadow-sm">
          <div>
            <h2 className="text-2xl font-bold tracking-tight">Privacy is an architecture, not a promise</h2>
            <p className="mt-1.5 max-w-lg text-sm text-muted">
              Keys in Keychain, consent before anything leaves your phone, no tracking SDKs.
            </p>
          </div>
          <div className="flex flex-wrap gap-3">
            <PrimaryPill href="/privacy/">Read the Privacy Policy</PrimaryPill>
            <PrimaryPill href="/download/" className="bg-ink hover:bg-black">
              Get for iOS →
            </PrimaryPill>
          </div>
        </div>
      </section>
    </main>
  );
}
