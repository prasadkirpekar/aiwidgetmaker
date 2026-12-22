import type { Metadata } from "next";
import Link from "next/link";
import { SUPPORT_EMAIL } from "@/data/content";
import { Breadcrumb, MosaicStrip, Sticker } from "@/components/mosaic";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Terms of Service",
  description:
    "Terms for AI Widget Maker: free core builder, optional non-expiring Widget AI credit packs, BYOK usage, and zero subscriptions.",
  path: "/terms/",
});

const SECTIONS = [
  {
    id: "free",
    n: "01",
    title: "Zero Subscriptions & Optional Credit Packs",
    body: "AI Widget Maker provides on-device widget building, 140+ templates, ChatGPT/Claude/Gemini MCP imports, and BYOK support with zero recurring subscriptions or automatic renewals. Hosted Widget AI uses optional, non-expiring consumable Apple In-App Purchase credit packs (60, 240, or 800 credits), billed and managed by Apple under App Store terms. Sign in with Apple uses an anonymous ID only, and you can delete your account anytime in Settings → Account → Delete Account.",
  },
  {
    id: "byok",
    n: "02",
    title: "Bring Your Own Key (BYOK)",
    body: "When using optional BYOK Mode with Anthropic, Google Gemini, OpenAI, or a custom/OpenAI-compatible endpoint, you are responsible for your own API account, usage, costs charged by that provider, and complying with your selected provider's terms of service and acceptable-use policies. Keys you add are stored only in your device's Keychain and sent only to the provider you chose. Invalid or revoked keys surface inline errors; cached widget snapshots remain available.",
  },
  {
    id: "widgetkit",
    n: "03",
    title: "iOS WidgetKit Limits",
    body: "Home Screen widget placement and background refresh frequency are governed by Apple iOS WidgetKit system budgets, not by AI Widget Maker. The app therefore offers honest refresh policies (Auto / Hourly / Manual-Tap), never promises fixed short-interval background refreshes, and never claims to pin widgets to your Home Screen programmatically — iOS provides no such API. Widgets fall back to cached snapshots when system budgets, rate limits, or device-lock states apply.",
  },
  {
    id: "app-store",
    n: "04",
    title: "App Store & Third-Party Terms",
    body: "Use of the iOS app is additionally subject to Apple's App Store terms and the licences of the open data services the app can optionally connect to (for example Open-Meteo). Provider names (Apple, Anthropic, Google, OpenAI) are used descriptively; no endorsement is implied. If any term here conflicts with a mandatory legal requirement in your jurisdiction, that requirement prevails for that provision only.",
  },
  {
    id: "contact",
    n: "05",
    title: "Contact",
    body: "Questions about these terms? Reach the app team directly — plain-English questions get plain-English answers.",
  },
];

export default function TermsPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "LEGAL", href: "/privacy/" },
            { label: "TERMS" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <h1 className="text-[52px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl">
              Clear terms.
              <br />
              No fine-print{" "}
              <span className="rounded-[14px] bg-berry px-3 text-white">games.</span>
            </h1>
            <div className="mt-5 flex flex-wrap gap-2">
              <Sticker>LAST UPDATED · DECEMBER 22, 2026</Sticker>
              <Sticker tone="lime">ZERO SUBSCRIPTIONS</Sticker>
              <Sticker tone="blue">PLAIN ENGLISH</Sticker>
            </div>
          </div>
          <div className="hidden lg:col-span-5 lg:block" aria-hidden="true" />
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <div className="grid gap-12 lg:grid-cols-[260px_1fr]">
          <aside className="lg:sticky lg:top-36 lg:self-start">
            <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">INDEX</p>
            <ul className="mt-3 space-y-2">
              {SECTIONS.map((s) => (
                <li key={s.id}>
                  <a
                    href={`#${s.id}`}
                    className="inline-flex min-h-10 items-center rounded-full border border-border bg-surface px-4 text-sm font-semibold shadow-sm transition hover:border-accent hover:text-accent-text"
                  >
                    {s.n} · {s.title}
                  </a>
                </li>
              ))}
            </ul>
            <div className="mt-8 rounded-[24px] bg-accent-soft p-6">
              <h2 className="font-bold text-accent-text">Plain English, on purpose</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">
                If a sentence here is unclear, email us and we’ll clarify it on this page.
              </p>
            </div>
            <p className="mt-5 text-sm text-muted">
              Also see:{" "}
              <Link href="/privacy/" className="font-semibold text-accent-text hover:underline">Privacy Policy</Link>
              {" · "}
              <Link href="/pricing/" className="font-semibold text-accent-text hover:underline">Pricing</Link>
            </p>
          </aside>

          <div className="max-w-3xl">
            {SECTIONS.map((s) => (
              <article key={s.id} id={s.id} className="border-t border-border py-10 first:border-t-0 first:pt-0">
                <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">
                  {s.n}
                </p>
                <h2 className="mt-3 text-2xl font-bold tracking-tight">{s.title}</h2>
                <p className="mt-3 text-[15px] leading-relaxed text-muted">{s.body}</p>
                {s.id === "contact" && (
                  <a
                    href={`mailto:${SUPPORT_EMAIL}`}
                    className="mt-4 inline-flex min-h-11 items-center rounded-full bg-accent px-5 text-sm font-semibold text-white shadow-sm transition hover:bg-accent-hover"
                  >
                    ✉ {SUPPORT_EMAIL}
                  </a>
                )}
              </article>
            ))}
          </div>
        </div>
      </section>
    </main>
  );
}
