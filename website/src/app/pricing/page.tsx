import type { Metadata } from "next";
import Link from "next/link";
import { Breadcrumb, ChapterLabel, MosaicStrip, PrimaryPill, Sticker } from "@/components/mosaic";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Pricing — Free Custom Widget Maker",
  description:
    "Free local builder, 142 custom widget templates, and ChatGPT/Claude import — plus optional credit packs or BYOK at $0 fee. Zero subscriptions.",
  path: "/pricing/",
});

const COMPARISON: { row: string; local: string; credits: string; byok: string }[] = [
  { row: "On-device Local Builder", local: "Included", credits: "Included", byok: "Included" },
  { row: "Template Gallery (140+)", local: "Included", credits: "Included", byok: "Included" },
  { row: "Calendar & Reminders (read-only)", local: "Included", credits: "Included", byok: "Included" },
  { row: "ChatGPT, Claude & Gemini MCP import", local: "Included", credits: "Included", byok: "Included" },
  { row: "Interactive Home Screen taps", local: "Included", credits: "Included", byok: "Included" },
  { row: "AI build & edit", local: "—", credits: "9 free starter · 3 cr build / 1 cr edit", byok: "Your provider’s plan · $0 app fee" },
  { row: "Optional packs (never expire)", local: "—", credits: "60 / 240 / 800 credits", byok: "—" },
  { row: "Subscription / auto-renewal", local: "None. Ever.", credits: "None. Ever.", byok: "None. Ever." },
];

const TEASER_FAQ = [
  {
    q: "Do I need an account or API key to start?",
    a: "No. The Local Builder, all 140+ templates, and ChatGPT/Claude/Gemini imports work with no API key required.",
  },
  {
    q: "How do Widget AI credits work?",
    a: "Sign in with Apple (anonymous ID only — no email or name) to claim 9 free starter credits. Building a new widget uses 3 credits and editing uses 1 credit. Optional packs (60 / 240 / 800 credits) never expire and never auto-renew.",
  },
  {
    q: "Is there a subscription?",
    a: "No — zero subscriptions, zero tiers, and zero renewals. If you prefer your own OpenAI, Anthropic, or Google Gemini API key (BYOK), the app fee is $0 forever.",
  },
];

export default function PricingPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "PRICING" }]} />
        <div className="mt-8 max-w-3xl">
          <h1 className="text-[52px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl lg:text-[84px]">
            <span className="inline-block rounded-[14px] bg-brandlime px-3 py-0.5 text-limeink">Free.</span>
            <br />
            Forever. Really.
          </h1>
          <p className="mt-5 max-w-xl text-lg leading-relaxed text-muted">
            Start free with the Local Builder, 140+ templates, and ChatGPT/Claude/Gemini imports.
            Want instant built-in AI? Claim 9 free starter credits or grab a non-expiring pack —
            or plug in your own API key at $0 app fee forever.
          </p>
          <div className="mt-5 flex flex-wrap gap-2">
            <Sticker tone="ink">ZERO SUBSCRIPTIONS</Sticker>
            <Sticker>9 FREE STARTER CREDITS</Sticker>
            <Sticker tone="blue">OPTIONAL PACKS NEVER EXPIRE</Sticker>
          </div>
        </div>
      </MosaicStrip>

      {/* Equal-height 2-column comparison cards */}
      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
        <div className="grid gap-6 lg:grid-cols-2">
          <div className="flex flex-col rounded-[28px] border border-border bg-surface p-8 shadow-sm sm:p-10">
            <div className="flex items-center justify-between">
              <Sticker tone="blue">ON-DEVICE</Sticker>
              <span className="font-mono text-xs font-bold text-success">FREE FOREVER</span>
            </div>
            <h2 className="mt-4 text-3xl font-black tracking-tight">
              Local Builder &amp; Template Gallery
            </h2>
            <p className="mt-2 max-w-md text-[15px] leading-relaxed text-muted">
              No API keys or account required. Design and customise native widgets
              completely offline on your iPhone.
            </p>
            <ul className="mt-6 space-y-2.5 text-[15px]">
              {[
                "On-device Local Builder",
                "Template Gallery — 140+ designs",
                "Apple Calendar & Reminders (read-only)",
                "ChatGPT, Claude & Gemini MCP import",
                "Interactive Home Screen taps",
                "Small / Medium / Large + Lock Screen",
              ].map((item) => (
                <li
                  key={item}
                  className="flex items-center justify-between rounded-full bg-surface-2 px-5 py-3 font-medium"
                >
                  {item}
                  <span className="font-mono text-xs font-bold text-success">INCLUDED</span>
                </li>
              ))}
            </ul>
          </div>

          <div className="flex flex-col rounded-[28px] bg-ink p-8 text-white shadow-sm sm:p-10">
            <div className="flex items-center justify-between">
              <span className="inline-flex rounded-full bg-brandlime px-3 py-1 font-mono text-[11px] font-bold tracking-wider text-limeink">
                WIDGET AI OR BYOK
              </span>
              <span className="font-mono text-xs font-bold text-brandlime">NO SUBSCRIPTIONS</span>
            </div>
            <h2 className="mt-4 text-3xl font-black tracking-tight">Choose how you power AI</h2>
            <p className="mt-2 text-[15px] leading-relaxed text-white/75">
              Use hosted Widget AI with zero setup (9 free starter credits, optional non-expiring
              packs of 60 / 240 / 800 credits) or connect your own key directly from iOS Keychain.
            </p>
            <div className="mt-6 grid grid-cols-3 gap-2.5 text-sm">
              {[
                ["OpenAI", "GPT direct"],
                ["Anthropic", "Claude direct"],
                ["Google Gemini", "Gemini direct"],
              ].map(([p, d]) => (
                <div key={p} className="rounded-2xl border border-white/15 bg-white/5 p-3">
                  <p className="font-bold">{p}</p>
                  <p className="mt-0.5 text-xs text-white/60">{d}</p>
                </div>
              ))}
            </div>
            <p className="mt-5 text-xs leading-relaxed text-white/60">
              Widget AI uses Sign in with Apple (anonymous ID only) so credits sync across devices,
              with one-tap account deletion in Settings. BYOK keys never leave your iPhone.
            </p>
            <Link
              href="/byok/"
              className="mt-auto inline-flex min-h-11 w-fit items-center rounded-full bg-brandlime px-5 text-sm font-bold text-limeink transition hover:opacity-90"
            >
              How BYOK works →
            </Link>
          </div>
        </div>
      </section>

      {/* Ruled comparison — honest rows, no fake crossed-out prices */}
      <section className="mx-auto w-full max-w-6xl px-4 pb-20 sm:px-6">
        <ChapterLabel index="01" title="Side by side, honestly" />
        {/* Mobile stacked comparison cards */}
        <div className="mt-8 space-y-3 md:hidden">
          {COMPARISON.map((r) => (
            <div key={r.row} className="rounded-2xl border border-border bg-surface p-4">
              <div className="text-sm font-bold text-foreground">{r.row}</div>
              <div className="mt-2.5 grid grid-cols-3 gap-2 text-xs">
                <div>
                  <div className="font-mono text-[10px] font-semibold uppercase tracking-wider text-muted">
                    Free
                  </div>
                  <div className="mt-0.5 text-muted">
                    {r.local === "Included" ? (
                      <span className="font-semibold text-success">✓ Included</span>
                    ) : (
                      r.local
                    )}
                  </div>
                </div>
                <div>
                  <div className="font-mono text-[10px] font-semibold uppercase tracking-wider text-muted">
                    Widget AI
                  </div>
                  <div className="mt-0.5 text-muted">
                    {r.credits === "Included" ? (
                      <span className="font-semibold text-success">✓ Included</span>
                    ) : (
                      r.credits
                    )}
                  </div>
                </div>
                <div>
                  <div className="font-mono text-[10px] font-semibold uppercase tracking-wider text-muted">
                    BYOK
                  </div>
                  <div className="mt-0.5 text-muted">
                    {r.byok === "Included" ? (
                      <span className="font-semibold text-success">✓ Included</span>
                    ) : (
                      r.byok
                    )}
                  </div>
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Desktop comparison table */}
        <div className="mt-10 hidden overflow-x-auto md:block">
          <table className="w-full min-w-[680px] text-left text-[15px]">
            <thead>
              <tr className="border-b-2 border-border">
                <th scope="col" className="py-3 pr-4 font-bold">You get</th>
                <th scope="col" className="py-3 pr-4 font-bold">Free (Local)</th>
                <th scope="col" className="py-3 pr-4 font-bold">Widget AI (Credits)</th>
                <th scope="col" className="py-3 font-bold">BYOK (Optional)</th>
              </tr>
            </thead>
            <tbody>
              {COMPARISON.map((r) => (
                <tr key={r.row} className="border-b border-border">
                  <th scope="row" className="py-3.5 pr-4 font-semibold">{r.row}</th>
                  <td className="py-3.5 pr-4 text-muted">
                    {r.local === "Included" ? <span className="font-semibold text-success">✓ Included</span> : r.local}
                  </td>
                  <td className="py-3.5 pr-4 text-muted">
                    {r.credits === "Included" ? <span className="font-semibold text-success">✓ Included</span> : r.credits}
                  </td>
                  <td className="py-3.5 text-muted">
                    {r.byok === "Included" ? <span className="font-semibold text-success">✓ Included</span> : r.byok}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className="mt-4 text-sm text-muted">
          Localized pack prices are shown directly inside the app via Apple In-App Purchase.
          BYOK usage is billed directly by your provider with $0 app fee.
        </p>
      </section>

      {/* FAQ teaser */}
      <section className="border-t border-border bg-surface">
        <div className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
          <h2 className="text-2xl font-black tracking-tight">Short answers</h2>
          <div className="mt-8 grid gap-4 md:grid-cols-3">
            {TEASER_FAQ.map((f) => (
              <div key={f.q} className="rounded-[24px] border border-border bg-background p-6">
                <h3 className="font-bold tracking-tight">{f.q}</h3>
                <p className="mt-2 text-sm leading-relaxed text-muted">{f.a}</p>
              </div>
            ))}
          </div>
          <div className="mt-10 flex flex-wrap gap-3">
            <PrimaryPill href="/download/">Get for iOS — Free</PrimaryPill>
            <PrimaryPill href="/support/faq/" className="bg-ink hover:bg-black">
              Full FAQ →
            </PrimaryPill>
          </div>
        </div>
      </section>
    </main>
  );
}
