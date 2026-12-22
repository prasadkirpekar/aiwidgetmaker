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
import { JsonLd } from "@/components/JsonLd";
import { APP_STORE_URL } from "@/data/content";

const HOME_SCHEMA = [
  {
    "@context": "https://schema.org",
    "@type": "WebSite",
    name: "AI Widget Maker",
    url: "https://aiwidgetmaker.app/",
    potentialAction: {
      "@type": "SearchAction",
      target: "https://aiwidgetmaker.app/gallery/?q={search_term_string}",
      "query-input": "required name=search_term_string",
    },
  },
  {
    "@context": "https://schema.org",
    "@type": "Organization",
    name: "AI Widget Maker",
    url: "https://aiwidgetmaker.app/",
    logo: "https://aiwidgetmaker.app/images/app-icon.png",
    sameAs: [APP_STORE_URL],
  },
  {
    "@context": "https://schema.org",
    "@type": "MobileApplication",
    name: "AI Widget Maker",
    operatingSystem: "iOS 17.0+",
    applicationCategory: "UtilitiesApplication",
    description:
      "Describe a widget in a sentence to create custom interactive iPhone Home Screen and Lock Screen widgets with AI in any language, start from 142 live templates, or import from ChatGPT, Claude, and Gemini.",
    url: "https://aiwidgetmaker.app/",
    downloadUrl: APP_STORE_URL,
    image: "https://aiwidgetmaker.app/images/og-cover.png",
    offers: {
      "@type": "Offer",
      price: "0",
      priceCurrency: "USD",
    },
  },
];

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
    body: "Open Widget Studio, type what you want to glance at, paste a link from ChatGPT or Claude, or pick a starter.",
    src: "/images/screen-v12-studio.png",
    alt: "AI Widget Maker v1.2 Widget Studio with starter prompts and Paste link button",
  },
  {
    n: "02",
    title: "Try & resize live",
    body: "A crisp, interactive widget appears with Small, Medium, and Large sizes — tap buttons live before adding it.",
    src: "/images/screen-v12-preview.png",
    alt: "Live Hydration Ring interactive widget preview with Small, Medium, and Large selectors",
  },
  {
    n: "03",
    title: "On your Home Screen",
    body: "Place it right below your apps and tap +1 to update your counter instantly — without ever opening the app.",
    src: "/images/screen-v12-homescreen.png",
    alt: "Interactive Hydration Ring widget placed live on an iPhone Home Screen",
  },
];

export default function Home() {
  return (
    <main className="flex-1">
      <JsonLd data={HOME_SCHEMA} />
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
        <div className="relative mx-auto w-full max-w-6xl px-4 pb-16 pt-28 sm:px-6 sm:pb-20 sm:pt-32 lg:pb-24 lg:pt-36">
          <div className="grid items-center gap-12 lg:grid-cols-12 lg:gap-10">
            {/* Left column — headline, copy, CTAs */}
            <div className="relative z-10 lg:col-span-6">
              <Sticker tone="blue">● NATIVE iOS · SWIFTUI &amp; WIDGETKIT</Sticker>
              <h1 className="mt-5 text-[44px] font-black leading-[1.1] tracking-[-0.04em] sm:text-6xl xl:text-[74px]">
                Describe it.
                <br />
                Tap it on your{" "}
                <span className="mt-1 inline-block rounded-[16px] bg-cobalt px-3.5 py-0.5 align-baseline text-white shadow-lg">
                  Home&nbsp;Screen.
                </span>
              </h1>
              <p className="mt-6 max-w-lg text-base leading-relaxed text-muted sm:text-lg">
                Describe a widget in a sentence to create custom interactive iPhone widgets with AI
                — in any language. Start from 142 live templates, use built-in Widget AI (5 free
                starter credits), connect BYOK, or import from ChatGPT, Claude &amp; Gemini. Zero
                subscriptions.
              </p>
              <div className="mt-8 flex flex-wrap items-center gap-3" id="download">
                <PrimaryPill href={APP_STORE_URL}>
                  <Image src="/images/app-icon-64.png" alt="" width={22} height={22} className="rounded-md" />
                  Download on the App Store
                </PrimaryPill>
                <GhostPill href="/studio/">Try the Studio ↓</GhostPill>
              </div>
              <p className="mt-4 font-mono text-[11px] font-semibold tracking-wider text-muted">
                iPHONE &amp; iPAD · 140+ TEMPLATES · NO SUBSCRIPTION · BYOK $0 FEE
              </p>
            </div>

            {/* Right column — balanced live widget bento above the fold */}
            <div className="relative z-10 lg:col-span-6">
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="relative sm:col-span-2">
                  <div className="hidden sm:block">
                    <CaptionChip className="absolute -top-3 right-3 z-20">LIVE · TAP +1</CaptionChip>
                  </div>
                  <WaterWidget />
                </div>
                <PickleballWidget />
                <MeetingWidget interactive={false} />
                <div className="sm:col-span-2">
                  <CountdownWidget />
                </div>
              </div>
              <div className="mt-5 flex flex-col items-center gap-2">
                <div className="w-full max-w-sm rounded-2xl bg-ink/90 p-3 shadow-lg">
                  <LockAccessories className="w-full" />
                </div>
                <p className="font-mono text-[10px] font-bold tracking-wider text-muted">
                  HOME SCREEN · LOCK SCREEN · LIVE INTERACTIVE
                </p>
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ---------- CHAPTER 01 — Journey, diagonally offset ---------- */}
      <section className="mx-auto w-full max-w-6xl px-4 py-20 sm:px-6 sm:py-28" id="widgets">
        <ChapterLabel index="01" title="Describe → Generate → Add" />
        <p className="mt-4 max-w-xl text-base text-muted">
          The real iPhone workflow, prompt to pinned widget. Nothing here is a mock
          rendering trick — every card above is a live widget with working taps.
        </p>
        <div className="mt-12 grid gap-8 md:grid-cols-3 lg:gap-10">
          {JOURNEY.map((step) => (
            <div key={step.n}>
              <div className="overflow-hidden rounded-[28px] border border-border bg-surface p-2 shadow-[0_18px_40px_rgba(15,23,42,0.12)]">
                <div className="overflow-hidden rounded-[22px] border border-border/60 bg-black">
                  <Image
                    src={step.src}
                    alt={step.alt}
                    width={402}
                    height={874}
                    loading="eager"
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
        <div className="mx-auto w-full max-w-6xl px-4 py-20 sm:px-6 sm:py-24">
          <div className="grid items-center gap-12 lg:grid-cols-12">
            <div className="lg:col-span-5">
              <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-white/70">
                CHAPTER 02
              </p>
              <h2 className="mt-3 text-4xl font-black leading-[1.02] tracking-[-0.03em] sm:text-5xl">
                No downloaded code. Ever.
              </h2>
              <p className="mt-4 max-w-lg text-base leading-relaxed text-white/85">
                Every generated widget is checked for readability, spacing, and safety, then
                rendered natively on your iPhone — never slow WebViews, never downloaded code.
              </p>
              <Link
                href="/features/"
                className="mt-6 inline-flex min-h-[52px] items-center rounded-full bg-white px-7 text-base font-semibold text-cobalt shadow-md transition hover:opacity-90"
              >
                How the engine works →
              </Link>
            </div>
            <div className="lg:col-span-7">
              <div className="grid items-start gap-5 sm:grid-cols-2">
                <PickleballWidget />
                <CountdownWidget interactive={false} />
              </div>
              <span className="mt-5 inline-flex rounded-full bg-white/15 px-3 py-1 font-mono text-[11px] font-bold tracking-wider">
                VALIDATED BEFORE RENDER · CACHED WHEN LIMITS HIT
              </span>
            </div>
          </div>
        </div>
      </section>

      {/* ---------- CHAPTER 03 — Editorial rows ---------- */}
      <section className="mx-auto w-full max-w-6xl px-4 py-20 sm:px-6 sm:py-28">
        <ChapterLabel index="03" title="Built the honest way" />
        <div className="mt-12 space-y-0">
          {[
            {
              n: "3.1",
              title: "Your keys stay on your iPhone",
              body: "Use hosted Widget AI with 5 free starter credits, or connect OpenAI, Anthropic, or Google Gemini with your key stored in iOS Keychain — never on our servers.",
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
              body: "Log water, check off a task, record a pickleball win, or undo — updates instantly on your Home Screen, app closed, zero cost.",
              href: "/features/",
              cta: "All features →",
            },
          ].map((row) => (
            <div
              key={row.n}
              className="grid gap-4 border-t border-border py-8 sm:grid-cols-12"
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
      <section className="mx-auto w-full max-w-6xl px-4 pb-20 sm:px-6">
        <div className="rounded-[32px] border border-border bg-surface p-8 shadow-sm sm:p-10">
          <div className="flex flex-wrap items-center justify-between gap-6">
            <div className="max-w-2xl">
              <div className="flex flex-wrap gap-2">
                <Sticker tone="blue">CHATGPT PLUGIN</Sticker>
                <Sticker tone="lime">CLAUDE CONNECTOR</Sticker>
                <Sticker tone="ink">GEMINI MCP</Sticker>
              </div>
              <h2 className="mt-4 text-3xl font-black tracking-[-0.02em] sm:text-4xl">
                Already pay for ChatGPT, Claude, or Gemini?
              </h2>
              <p className="mt-2 text-[15px] leading-relaxed text-muted">
                Connect once, design interactive widgets that fit Small, Medium, or Large in chat,
                and tap to open them straight in AI Widget Maker — zero API keys required.
              </p>
            </div>
            <PrimaryPill href="/plugins/">Connect your assistant →</PrimaryPill>
          </div>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-24 sm:px-6">
        <ChapterLabel index="04" title="Free means free" />
        <div className="mt-10 grid gap-6 md:grid-cols-2">
          <div className="flex flex-col rounded-[28px] border border-border bg-surface p-8 shadow-sm">
            <div className="flex items-center justify-between">
              <Sticker tone="blue">ON-DEVICE</Sticker>
              <span className="font-mono text-xs font-bold text-success">FREE FOREVER</span>
            </div>
            <h3 className="mt-4 text-2xl font-black tracking-tight">
              142 Live Templates
            </h3>
            <p className="mt-2 text-sm leading-relaxed text-muted">
              No API keys or account needed to start. Design, customize, or import widgets
              from ChatGPT, Claude &amp; Gemini — all with zero subscriptions.
            </p>
            <Link href="/pricing/" className="mt-auto pt-6 text-sm font-bold text-accent-text hover:underline">
              See pricing details →
            </Link>
          </div>
          <div className="flex flex-col rounded-[28px] bg-ink p-8 text-white shadow-sm">
            <div className="flex items-center justify-between">
              <span className="inline-flex rounded-full bg-brandlime px-3 py-1 font-mono text-[11px] font-bold tracking-wider text-limeink">
                WIDGET AI OR BYOK
              </span>
              <span className="font-mono text-xs font-bold text-brandlime">NO SUBSCRIPTIONS</span>
            </div>
            <h3 className="mt-4 text-2xl font-black tracking-tight">Credits or your own key</h3>
            <p className="mt-2 text-sm leading-relaxed text-white/75">
              Sign in with Apple to claim 5 free Widget AI starter credits (optional packs never
              expire) — or connect OpenAI, Anthropic, or Gemini directly from your iPhone.
            </p>
            <Link href="/byok/" className="mt-auto pt-6 text-sm font-bold text-brandlime hover:underline">
              How BYOK works →
            </Link>
          </div>
        </div>
      </section>

      {/* ---------- Lime download band ---------- */}
      <section className="bg-brandlime text-limeink">
        <div className="mx-auto flex w-full max-w-6xl flex-wrap items-center justify-between gap-6 px-4 py-14 sm:px-6">
          <div>
            <h2 className="text-3xl font-black tracking-[-0.02em] sm:text-4xl">
              Get AI Widget Maker
            </h2>
            <p className="mt-1 text-[15px] text-limeink/75">
              iPhone &amp; iPad · Free to use · Zero subscriptions — ever.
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
