import type { Metadata } from "next";
import Link from "next/link";
import { MeetingWidget } from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";

export const metadata: Metadata = {
  title: "BYOK Providers",
  description:
    "Bring your own Anthropic, Gemini, OpenAI, or custom endpoint key. Keys live in iOS Keychain, requests go direct from your iPhone, $0 app fee forever.",
};

const PROVIDERS = [
  {
    name: "Anthropic",
    endpoint: "POST api.anthropic.com/v1/messages",
    auth: "x-api-key header",
    builder: "Claude (high-reasoning)",
    refresh: "Claude fast tier",
    connected: true,
  },
  {
    name: "Google Gemini",
    endpoint: "POST generativelanguage.googleapis.com/v1beta/…:generateContent",
    auth: "x-goog-api-key header",
    builder: "Gemini Pro tier",
    refresh: "Gemini Flash tier",
    connected: false,
  },
  {
    name: "OpenAI",
    endpoint: "POST api.openai.com/v1/chat/completions",
    auth: "Authorization: Bearer",
    builder: "GPT flagship tier",
    refresh: "GPT mini tier",
    connected: false,
  },
  {
    name: "Custom / OpenRouter / Ollama",
    endpoint: "POST <your-base-url>/chat/completions",
    auth: "Bearer (optional for LAN Ollama)",
    builder: "Your chosen coder model",
    refresh: "Your chosen fast model",
    connected: false,
  },
];

export default function ByokPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "PRICING", href: "/pricing/" },
            { label: "BYOK" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="Your key."
              highlight="Your iPhone."
              sub="No intermediary server, no uploads, no app fee. BYOK is 100% free forever — you only ever pay your provider, directly."
            />
          </div>
          <div className="hidden rotate-2 lg:col-span-5 lg:block">
            <MeetingWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6">
        <ChapterLabel index="01" title="Providers — oversized rows, honest details" />
        <div className="mt-10 space-y-4">
          {PROVIDERS.map((p) => (
            <article
              key={p.name}
              className="rounded-[28px] border border-border bg-surface p-6 shadow-sm sm:p-8"
            >
              <div className="flex flex-wrap items-center justify-between gap-3">
                <h2 className="text-2xl font-black tracking-tight">{p.name}</h2>
                <span
                  className={`inline-flex items-center gap-1.5 rounded-full px-3 py-1 font-mono text-[11px] font-bold tracking-wider ${
                    p.connected ? "bg-success-soft text-success" : "bg-surface-2 text-muted"
                  }`}
                >
                  <span className="h-1.5 w-1.5 rounded-full bg-current" aria-hidden="true" />
                  {p.connected ? "EXAMPLE · CONNECTED" : "NOT ADDED"}
                </span>
              </div>
              <p className="mt-2 break-all font-mono text-[13px] text-muted">{p.endpoint}</p>
              <div className="mt-4 flex flex-wrap gap-2">
                <Sticker>{p.auth.toUpperCase()}</Sticker>
                <Sticker tone="blue">BUILDER · {p.builder.toUpperCase()}</Sticker>
                <Sticker>REFRESH &amp; ASK · {p.refresh.toUpperCase()}</Sticker>
              </div>
              {p.name.startsWith("Custom") && (
                <p className="mt-4 max-w-2xl text-sm leading-relaxed text-muted">
                  On iPhone, <code className="rounded bg-surface-2 px-1.5 py-0.5 font-mono text-[13px]">localhost</code>{" "}
                  is the phone itself — so we never pre-fill it. Use a Tailscale/LAN address like{" "}
                  <code className="rounded bg-surface-2 px-1.5 py-0.5 font-mono text-[13px]">https://ollama.your-tailnet.ts.net/v1</code>{" "}
                  (or a LAN IP with Local Network permission).
                </p>
              )}
            </article>
          ))}
        </div>
      </section>

      {/* Keychain band */}
      <section className="bg-ink text-white">
        <div className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20">
          <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-brandlime">
            CHAPTER 02
          </p>
          <h2 className="mt-3 max-w-2xl text-3xl font-black tracking-[-0.02em] sm:text-4xl">
            Keys live in iOS Keychain. Full stop.
          </h2>
          <div className="mt-8 grid gap-4 sm:grid-cols-3">
            {[
              ["Never uploaded", "Requests go iPhone → provider. There is no AI Widget Maker server in the BYOK path."],
              ["Excluded from backups", "Keychain secrets are device-only; local widget backup exports omit them by design."],
              ["401 handled inline", "An invalid key shows a banner on that provider. Your widgets keep their last cached snapshot."],
            ].map(([t, b]) => (
              <div key={t} className="rounded-[24px] border border-white/12 bg-white/5 p-6">
                <h3 className="text-lg font-bold">{t}</h3>
                <p className="mt-2 text-sm leading-relaxed text-white/70">{b}</p>
              </div>
            ))}
          </div>
          <p className="mt-6 inline-flex items-center gap-2 rounded-full bg-[#F87171]/15 px-4 py-2 text-sm font-medium text-[#FCA5A5]">
            Invalid Key (401) — re-enter a valid key above. Local widgets are unaffected.
          </p>
        </div>
      </section>

      {/* Dual-model routing */}
      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="03" title="Dual-model routing, explained" />
        <div className="mt-10 flex flex-col items-stretch gap-3 lg:flex-row lg:items-center">
          <div className="flex-1 rounded-[24px] bg-cobalt p-6 text-white">
            <p className="font-mono text-[11px] font-bold tracking-widest text-white/70">BUILDER MODEL</p>
            <p className="mt-2 text-xl font-bold">Create &amp; edit</p>
            <p className="mt-1 text-sm text-white/80">High-reasoning model writes the validated widget spec.</p>
          </div>
          <span aria-hidden="true" className="self-center text-2xl font-black text-accent-text">→</span>
          <div className="flex-1 rounded-[24px] border border-border bg-surface p-6 text-center shadow-sm">
            <p className="font-mono text-[11px] font-bold tracking-widest text-muted">VALIDATED WIDGETSPEC</p>
            <p className="mt-2 font-mono text-sm">depth ≤ 6 · nodes ≤ 40 · ≥ 11pt</p>
            <p className="mt-1 text-sm text-muted">One automatic JSON-repair retry if a model misbehaves.</p>
          </div>
          <span aria-hidden="true" className="self-center text-2xl font-black text-accent-text">→</span>
          <div className="flex-1 rounded-[24px] border-2 border-accent/40 bg-surface p-6 shadow-sm">
            <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">REFRESH &amp; ASK MODEL</p>
            <p className="mt-2 text-xl font-bold">Summaries &amp; answers</p>
            <p className="mt-1 text-sm text-muted">Fast/cheap tier (~20× lower cost) for refreshes and Ask AI.</p>
          </div>
        </div>
        <p className="mt-8 max-w-2xl text-[15px] leading-relaxed text-muted">
          You pick both models per provider in Settings, and cap daily AI calls with a
          stepper. Switch back to the Local Builder any time — no key required, nothing
          leaves your phone.
        </p>
      </section>

      <section className="mx-auto w-full max-w-7xl px-4 pb-20 sm:px-6">
        <div className="flex flex-wrap items-center justify-between gap-6 rounded-[28px] border border-border bg-surface p-8 shadow-sm">
          <div>
            <h2 className="text-2xl font-bold tracking-tight">Consent before anything leaves your phone</h2>
            <p className="mt-1.5 max-w-lg text-sm text-muted">
              The first AI request always stops at a plain-English disclosure. BYOK sends go
              direct to the provider you chose — nobody else.
            </p>
          </div>
          <div className="flex flex-wrap gap-3">
            <PrimaryPill href="/privacy/">Privacy disclosure</PrimaryPill>
            <PrimaryPill href="/pricing/" className="bg-ink hover:bg-black">
              Back to pricing
            </PrimaryPill>
          </div>
        </div>
        <p className="mt-6 text-sm text-muted">
          Setting keys up from a data source instead?{" "}
          <Link href="/data-sources/" className="font-semibold text-accent-text hover:underline">
            Data Sources &amp; Remote MCP →
          </Link>
        </p>
      </section>
    </main>
  );
}
