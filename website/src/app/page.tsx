import Image from "next/image";
import Link from "next/link";
import {
  CountdownWidget,
  LockAccessories,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { ChapterLabel, GhostPill, PrimaryPill, Sticker } from "@/components/mosaic";

function CaptionChip({ children, className = "" }: { children: React.ReactNode; className?: string }) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full bg-ink/85 px-3 py-1 font-mono text-[11px] font-bold tracking-wider text-white shadow-md backdrop-blur ${className}`}
    >
      <span className="h-1.5 w-1.5 rounded-full bg-brandlime" aria-hidden="true" />
      {children}
    </span>
  );
}

const JOURNEY = [
  {
    n: "01",
    title: "Describe it",
    body: "Open the Widget Studio, say what you want to glance at, or tap a starter like Daily Hydration Ring.",
    src: "/images/screen-02.png",
    alt: "Widget Studio with starter prompts",
    rotate: "-rotate-2",
    offset: "",
  },
  {
    n: "02",
    title: "It builds, live",
    body: "A native SwiftUI widget appears with S/M/L sizes, Light/Dark/Tinted surfaces, and working tap targets.",
    src: "/images/screen-06.png",
    alt: "Generated hydration widget with size and surface selectors",
    rotate: "rotate-1",
    offset: "lg:translate-y-10",
  },
  {
    n: "03",
    title: "On your Home Screen",
    body: "Pick it in the iOS widget picker, place it, and tap +1 without ever opening the app.",
    src: "/images/screen-homescreen.png",
    alt: "Widgets arranged on a Home Screen",
    rotate: "-rotate-1",
    offset: "lg:translate-y-20",
  },
];

export default function Home() {
  return (
    <main className="flex-1">
      {/* ---------- MOSAIC HERO (full-bleed wallpaper, widgets are the layout) ---------- */}
      <section className="wallpaper relative overflow-hidden">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 opacity-40"
          style={{
            backgroundImage: "radial-gradient(var(--surface-3) 1.5px, transparent 1.5px)",
            backgroundSize: "30px 30px",
          }}
        />
        <div className="relative mx-auto w-full max-w-7xl px-4 pb-16 pt-28 sm:px-6 sm:pb-20 sm:pt-32 lg:pb-24 lg:pt-36">
          <div className="grid items-center gap-12 lg:grid-cols-12 lg:gap-10">
            {/* Left column — headline, copy, CTAs */}
            <div className="relative z-10 lg:col-span-6">
              <Sticker tone="blue">● NATIVE iOS 17+ · SWIFTUI &amp; WIDGETKIT</Sticker>
              <h1 className="mt-5 text-[44px] font-black leading-[1.1] tracking-[-0.04em] sm:text-6xl xl:text-[74px]">
                Describe it.
                <br />
                Tap it on your{" "}
                <span className="mt-1 inline-block rounded-[16px] bg-cobalt px-3.5 py-0.5 align-baseline text-white shadow-lg">
                  Home&nbsp;Screen.
                </span>
              </h1>
              <p className="mt-6 max-w-lg text-base leading-relaxed text-muted sm:text-lg">
                Plain-English prompts become native, interactive iPhone widgets — built
                on-device, from offline templates, or with your own AI key. Free forever.
                Zero subscriptions.
              </p>
              <div className="mt-8 flex flex-wrap items-center gap-3" id="download">
                <PrimaryPill href="/download/">
                  <Image src="/images/app-icon-64.png" alt="" width={22} height={22} className="rounded-md" />
                  Download on the App Store
                </PrimaryPill>
                <GhostPill href="/studio/">Try the Studio ↓</GhostPill>
              </div>
              <p className="mt-4 font-mono text-[11px] font-semibold tracking-wider text-muted">
                iOS 17+ · NO SUBSCRIPTION · BYOK $0 FEE
              </p>
            </div>

            {/* Right column — balanced live widget bento above the fold */}
            <div className="relative z-10 lg:col-span-6">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="relative">
                  <div className="hidden sm:block">
                    <CaptionChip className="absolute -top-3 right-3 z-20">LIVE · TAP +1</CaptionChip>
                  </div>
                  <WaterWidget />
                </div>
                <PickleballWidget />
                <div className="sm:col-span-2">
                  <MeetingWidget interactive={false} />
                </div>
                <div className="sm:col-span-2">
                  <CountdownWidget />
                </div>
              </div>
              <div className="mt-5 flex flex-col items-center gap-2">
                <LockAccessories className="w-full max-w-sm" />
                <p className="font-mono text-[10px] font-bold tracking-wider text-muted">
                  HOME SCREEN · LOCK SCREEN ACCESSORIES · LIVE INTERACTIVE
                </p>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ---------- CHAPTER 01 — Journey, diagonally offset ---------- */}
      <section className="mx-auto w-full max-w-7xl px-4 py-20 sm:px-6 sm:py-28" id="widgets">
        <ChapterLabel index="01" title="Describe → Generate → Add" />
        <p className="mt-4 max-w-xl text-base text-muted">
          The real iPhone workflow, prompt to pinned widget. Nothing here is a mock
          rendering trick — every card above is a live widget with working taps.
        </p>
        <div className="mt-12 grid gap-10 md:grid-cols-3 lg:gap-14">
          {JOURNEY.map((step) => (
            <div key={step.n} className={step.offset}>
              <div
                className={`overflow-hidden rounded-[30px] border border-border bg-surface p-2.5 shadow-[0_20px_50px_rgba(15,23,42,0.14)] transition-transform duration-300 hover:rotate-0 ${step.rotate}`}
              >
                <div className="overflow-hidden rounded-[22px] border border-border/60 bg-black">
                  <Image
                    src={step.src}
                    alt={step.alt}
                    width={402}
                    height={874}
                    className="h-auto w-full object-cover"
                  />
                </div>
              </div>
              <p className="mt-5 font-mono text-xs font-bold tracking-widest text-accent-text">
                STEP {step.n}
              </p>
              <h3 className="mt-1 text-xl font-bold tracking-tight">{step.title}</h3>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">{step.body}</p>
            </div>
          ))}
        </div>
      </section>

      {/* ---------- CHAPTER 02 — Cobalt band ---------- */}
      <section className="relative overflow-hidden bg-cobalt text-white">
        <div className="mx-auto w-full max-w-7xl px-4 py-20 sm:px-6 sm:py-24">
          <div className="grid items-center gap-12 lg:grid-cols-12">
            <div className="lg:col-span-6">
              <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-white/70">
                CHAPTER 02
              </p>
              <h2 className="mt-3 text-4xl font-black leading-[1.02] tracking-[-0.03em] sm:text-5xl">
                No downloaded code. Ever.
              </h2>
              <p className="mt-4 max-w-lg text-base leading-relaxed text-white/85">
                AI output is validated as a strictly typed declarative spec, then rendered
                only through pre-compiled SwiftUI components. Depth ≤ 6, nodes ≤ 40,
                type ≥ 11pt, HTTPS allowlists enforced — so widgets are fast, honest,
                and App-Store-clean by construction.
              </p>
              <Link
                href="/features/"
                className="mt-6 inline-flex min-h-[52px] items-center rounded-full bg-white px-7 text-base font-semibold text-cobalt shadow-md transition hover:opacity-90"
              >
                How the engine works →
              </Link>
            </div>
            <div className="relative lg:col-span-6">
              <div className="grid gap-5 sm:grid-cols-2">
                <div className="-rotate-2">
                  <PickleballWidget />
                </div>
                <div className="rotate-2 sm:translate-y-8">
                  <CountdownWidget interactive={false} />
                </div>
              </div>
              <span className="mt-8 inline-flex rounded-full bg-white/15 px-3 py-1 font-mono text-[11px] font-bold tracking-wider sm:mt-4">
                VALIDATED BEFORE RENDER · CACHED WHEN LIMITS HIT
              </span>
            </div>
          </div>
        </div>
      </section>

      {/* ---------- CHAPTER 03 — Editorial rows ---------- */}
      <section className="mx-auto w-full max-w-7xl px-4 py-20 sm:px-6 sm:py-28">
        <ChapterLabel index="03" title="Built the honest way" />
        <div className="mt-12 space-y-0">
          {[
            {
              n: "3.1",
              title: "Your keys stay on your iPhone",
              body: "Anthropic, Gemini, OpenAI, or your own endpoint — keys live in iOS Keychain and requests go directly from your device. We never see them.",
              href: "/byok/",
              cta: "BYOK providers →",
            },
            {
              n: "3.2",
              title: "Refresh cadences iOS actually honours",
              body: "Auto (30–60 min), Hourly, or Manual / Tap. No fake 5-minute promises, no fake “pin to Home Screen” switch — cached snapshots instead of blank widgets.",
              href: "/widgets/",
              cta: "Sizes & Home Screen guide →",
            },
            {
              n: "3.3",
              title: "Tap right from your Home Screen",
              body: "Log water, toggle checklist items, record a pickleball win, or undo — interactive AppIntents update the widget instantly, app closed, zero cost.",
              href: "/features/",
              cta: "All features →",
            },
          ].map((row, i) => (
            <div
              key={row.n}
              className={`grid gap-4 border-t border-border py-8 sm:grid-cols-12 ${
                i === 1 ? "sm:pl-16" : i === 2 ? "sm:pl-32" : ""
              }`}
            >
              <p className="font-mono text-sm font-bold text-accent-text sm:col-span-1">{row.n}</p>
              <h3 className="text-2xl font-bold tracking-tight sm:col-span-5">{row.title}</h3>
              <p className="text-[15px] leading-relaxed text-muted sm:col-span-4">{row.body}</p>
              <Link
                href={row.href}
                className="self-start text-sm font-bold text-accent-text hover:underline sm:col-span-2 sm:text-right"
              >
                {row.cta}
              </Link>
            </div>
          ))}
        </div>
      </section>

      {/* ---------- Pricing teaser — overlapping panels ---------- */}
      <section className="mx-auto w-full max-w-7xl px-4 pb-24 sm:px-6">
        <ChapterLabel index="04" title="Free means free" />
        <div className="relative mt-12 lg:pr-[240px]">
          <div className="relative z-10 max-w-xl rounded-[28px] border border-border bg-surface p-8 shadow-[0_24px_60px_rgba(15,23,42,0.12)]">
            <div className="flex items-center justify-between">
              <Sticker tone="blue">ON-DEVICE</Sticker>
              <span className="font-mono text-xs font-bold text-success">FREE FOREVER</span>
            </div>
            <h3 className="mt-4 text-2xl font-black tracking-tight">
              Local Builder + Template Gallery
            </h3>
            <p className="mt-2 text-sm leading-relaxed text-muted">
              No API keys, no account. Design and customise native widgets completely
              offline on your iPhone.
            </p>
            <Link href="/pricing/" className="mt-5 inline-block text-sm font-bold text-accent-text hover:underline">
              See pricing details →
            </Link>
          </div>
          <div className="relative z-0 mt-4 rounded-[28px] bg-ink p-8 text-white shadow-xl lg:absolute lg:right-0 lg:top-16 lg:mt-0 lg:w-[430px]">
            <div className="flex items-center justify-between">
              <span className="inline-flex rounded-full bg-brandlime px-3 py-1 font-mono text-[11px] font-bold tracking-wider text-limeink">
                OPTIONAL BYOK
              </span>
              <span className="font-mono text-xs font-bold text-brandlime">$0 APP FEE FOREVER</span>
            </div>
            <h3 className="mt-4 text-2xl font-black tracking-tight">Bring your own AI key</h3>
            <p className="mt-2 text-sm leading-relaxed text-white/75">
              Anthropic, Google Gemini, OpenAI, or your own endpoint — direct from your
              iPhone, stored in Keychain.
            </p>
            <Link href="/byok/" className="mt-5 inline-block text-sm font-bold text-brandlime hover:underline">
              How BYOK works →
            </Link>
          </div>
          <div className="hidden lg:block lg:h-[150px]" aria-hidden="true" />
        </div>
      </section>

      {/* ---------- Lime download band ---------- */}
      <section className="bg-brandlime text-limeink">
        <div className="mx-auto flex w-full max-w-7xl flex-wrap items-center justify-between gap-6 px-4 py-14 sm:px-6">
          <div>
            <h2 className="text-3xl font-black tracking-[-0.02em] sm:text-4xl">
              Get AI Widget Maker
            </h2>
            <p className="mt-1 text-[15px] text-limeink/75">
              iOS 17+ · Free to use · Zero subscriptions — ever.
            </p>
          </div>
          <PrimaryPill href="/download/" className="bg-ink hover:bg-black">
            Get for iOS →
          </PrimaryPill>
        </div>
      </section>
    </main>
  );
}
