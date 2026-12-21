import type { Metadata } from "next";
import Link from "next/link";
import { CountdownWidget } from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PrimaryPill, Sticker } from "@/components/mosaic";

export const metadata: Metadata = {
  title: "Pricing",
  description:
    "Free forever. Local Builder and Template Gallery included, BYOK at $0 app fee, zero subscriptions — no credit packs, no tiers.",
};

const COMPARISON: { row: string; local: string; byok: string }[] = [
  { row: "On-device Local Builder", local: "Included", byok: "Included" },
  { row: "Offline Template Gallery (8)", local: "Included", byok: "Included" },
  { row: "Calendar, Reminders & Health (read-only)", local: "Included", byok: "Included" },
  { row: "Home Screen taps (AppIntents)", local: "Included", byok: "Included" },
  { row: "AI build / edit / ask", local: "—", byok: "Your provider’s plan · $0 app fee" },
  { row: "AI keys on your servers", local: "Never", byok: "Never — Keychain only" },
  { row: "Subscription", local: "None. Ever.", byok: "None. Ever." },
];

const TEASER_FAQ = [
  {
    q: "Do I need a key?",
    a: "No. The Local Builder and every gallery template work immediately, offline, with no account.",
  },
  {
    q: "What does BYOK cost?",
    a: "$0 in app fees, forever. You pay your AI provider directly for whatever you use — that's their meter, not ours.",
  },
  {
    q: "Is there a subscription or credit pack hiding anywhere?",
    a: "No. No tiers, no packs, no renewals. If a future hosted option ever appears, it will be opt-in and clearly labelled — the free path above stays free.",
  },
];

export default function PricingPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "PRICING" }]} />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <h1 className="text-[52px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl lg:text-[84px]">
              <span className="inline-block rounded-[14px] bg-brandlime px-3 py-0.5 text-limeink">Free.</span>
              <br />
              Forever. Really.
            </h1>
            <p className="mt-5 max-w-xl text-lg leading-relaxed text-muted">
              Build unlimited widgets offline with the Local Builder and Template Gallery,
              or plug in your own AI API key for $0 app fee forever.
            </p>
            <div className="mt-5 flex flex-wrap gap-2">
              <Sticker tone="ink">ZERO SUBSCRIPTIONS</Sticker>
              <Sticker>NO ACCOUNT</Sticker>
              <Sticker tone="blue">NO CREDIT PACKS</Sticker>
            </div>
          </div>
          <div className="hidden -rotate-2 lg:col-span-5 lg:block">
            <CountdownWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      {/* Overlapping panels — deliberately not a SaaS pricing table */}
      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20">
        <div className="relative lg:pr-[300px]">
          <div className="relative z-10 max-w-2xl rounded-[28px] border border-border bg-surface p-8 shadow-[0_24px_60px_rgba(15,23,42,0.12)] sm:p-10">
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
                "Offline Template Gallery — all 8",
                "Apple Calendar & Reminders (read-only)",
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

          <div className="relative z-0 mt-5 rounded-[28px] bg-ink p-8 text-white shadow-xl sm:p-10 lg:absolute lg:right-0 lg:top-24 lg:mt-0 lg:w-[460px]">
            <div className="flex items-center justify-between">
              <span className="inline-flex rounded-full bg-brandlime px-3 py-1 font-mono text-[11px] font-bold tracking-wider text-limeink">
                OPTIONAL BYOK
              </span>
              <span className="font-mono text-xs font-bold text-brandlime">$0 APP FEE FOREVER</span>
            </div>
            <h2 className="mt-4 text-3xl font-black tracking-tight">Bring Your Own AI Key</h2>
            <p className="mt-2 text-[15px] leading-relaxed text-white/75">
              Store your provider key in iOS Keychain and talk directly from your iPhone
              to your chosen model.
            </p>
            <div className="mt-6 grid grid-cols-3 gap-2.5 text-sm">
              {[
                ["Anthropic", "Claude direct"],
                ["Google Gemini", "Gemini direct"],
                ["OpenAI", "GPT direct"],
              ].map(([p, d]) => (
                <div key={p} className="rounded-2xl border border-white/15 bg-white/5 p-3">
                  <p className="font-bold">{p}</p>
                  <p className="mt-0.5 text-xs text-white/60">{d}</p>
                </div>
              ))}
            </div>
            <p className="mt-5 text-xs leading-relaxed text-white/60">
              Plus custom/OpenAI-compatible endpoints (OpenRouter, LAN/Tailscale Ollama),
              automatic JSON-repair retry, and explicit third-party AI consent disclosure.
            </p>
            <Link
              href="/byok/"
              className="mt-5 inline-flex min-h-11 items-center rounded-full bg-brandlime px-5 text-sm font-bold text-limeink transition hover:opacity-90"
            >
              How BYOK works →
            </Link>
          </div>
          <div className="hidden lg:block lg:h-[190px]" aria-hidden="true" />
        </div>
      </section>

      {/* Ruled comparison — honest rows, no fake crossed-out prices */}
      <section className="mx-auto w-full max-w-7xl px-4 pb-20 sm:px-6">
        <ChapterLabel index="01" title="Side by side, honestly" />
        {/* Mobile stacked comparison cards */}
        <div className="mt-8 space-y-3 md:hidden">
          {COMPARISON.map((r) => (
            <div key={r.row} className="rounded-2xl border border-border bg-surface p-4">
              <div className="text-sm font-bold text-foreground">{r.row}</div>
              <div className="mt-2.5 grid grid-cols-2 gap-3 text-xs">
                <div>
                  <div className="font-mono text-[10px] font-semibold uppercase tracking-wider text-muted">
                    Local Builder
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
                    + BYOK (optional)
                  </div>
                  <div className="mt-0.5 text-muted">{r.byok}</div>
                </div>
              </div>
            </div>
          ))}
        </div>

        {/* Desktop comparison table */}
        <div className="mt-10 hidden overflow-x-auto md:block">
          <table className="w-full min-w-[640px] text-left text-[15px]">
            <thead>
              <tr className="border-b-2 border-border">
                <th scope="col" className="py-3 pr-4 font-bold">You get</th>
                <th scope="col" className="py-3 pr-4 font-bold">Local Builder</th>
                <th scope="col" className="py-3 font-bold">+ BYOK (optional)</th>
              </tr>
            </thead>
            <tbody>
              {COMPARISON.map((r) => (
                <tr key={r.row} className="border-b border-border">
                  <th scope="row" className="py-3.5 pr-4 font-semibold">{r.row}</th>
                  <td className="py-3.5 pr-4 text-muted">
                    {r.local === "Included" ? <span className="font-semibold text-success">✓ Included</span> : r.local}
                  </td>
                  <td className="py-3.5 text-muted">{r.byok}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className="mt-4 text-sm text-muted">
          BYOK usage is billed by your provider under your own plan. The app itself never
          charges for it.
        </p>
      </section>

      {/* FAQ teaser */}
      <section className="border-t border-border bg-surface">
        <div className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6">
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
