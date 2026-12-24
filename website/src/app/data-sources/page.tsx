import type { Metadata } from "next";
import Link from "next/link";
import { GithubWidget, HealthWidget, MeetingWidget, RunWidget } from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Data Sources & Roadmap for Custom Widgets",
  description:
    "Connect live Apple Calendar & Reminders, Open-Meteo Weather, custom REST & RSS feeds, read-only Remote MCP, and Apple Shortcuts — with Apple Health on our roadmap.",
  path: "/data-sources/",
});

const NATIVE = [
  {
    title: "Apple Calendar & Reminders (Available Now)",
    note: "EventKit · read-only · stays on-device",
    body: "Upcoming meetings and selected checklists appear in widgets without uploads, tracking, or unlinking your data to any server.",
    widget: <MeetingWidget interactive={false} />,
  },
  {
    title: "Apple Health (Coming Soon)",
    note: "Roadmap · refreshes while unlocked",
    body: "Planned read-only HealthKit integration. When unlocked, steps and activity read locally; when locked, widgets cleanly keep their last snapshot.",
    widget: <HealthWidget />,
  },
  {
    title: "Open-Meteo Weather (Available Now)",
    note: "Server-cached · city or place · no API key",
    body: "Live 17-field Open-Meteo forecasts by city or place name — no GPS permission prompt required and precise coordinates never leave your device.",
    widget: <RunWidget />,
  },
];

export default function DataSourcesPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "FEATURES", href: "/features/" },
            { label: "DATA & MCP" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="Your data stays"
              highlight="yours."
              sub="Native sources read locally, tokens live in Keychain, and Remote MCP is stateless and read-only by default."
            />
          </div>
          <div className="hidden lg:col-span-5 lg:block">
            <GithubWidget />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <ChapterLabel index="01" title="Native, on-device sources" />
        <div className="mt-10 space-y-12">
          {NATIVE.map((s, i) => (
            <div
              key={s.title}
              className={`grid items-center gap-8 lg:grid-cols-12 ${
                i % 2 === 1 ? "lg:[&>*:first-child]:order-2" : ""
              }`}
            >
              <div className={`lg:col-span-6 ${i % 2 === 0 ? "" : ""}`}>
                {s.widget}
              </div>
              <div className="lg:col-span-6">
                <Sticker tone="blue">{s.note.toUpperCase()}</Sticker>
                <h2 className="mt-3 text-2xl font-bold tracking-tight sm:text-3xl">{s.title}</h2>
                <p className="mt-2 max-w-lg text-[15px] leading-relaxed text-muted">{s.body}</p>
              </div>
            </div>
          ))}
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-16 sm:px-6">
        <div className="rounded-[24px] border border-border bg-surface p-6 sm:flex sm:items-center sm:justify-between sm:gap-6">
          <div>
            <Sticker tone="blue">BUILD IN CHAT</Sticker>
            <h3 className="mt-2 text-lg font-bold tracking-tight">
              Looking for our ChatGPT Plugin, Claude Connector, or Gemini setup?
            </h3>
            <p className="mt-1 text-sm text-muted">
              Connect https://aiwidgetmaker.app/mcp to design widgets in chat and import them in one tap.
            </p>
          </div>
          <Link href="/plugins/" className="mt-4 inline-block shrink-0 text-sm font-bold text-accent-text hover:underline sm:mt-0">
            Open Plugins guide →
          </Link>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-16 sm:px-6">
        <ChapterLabel index="02" title="Connect any REST API, RSS feed, or Apple Shortcut (Available Now)" />
        <p className="mt-4 max-w-2xl text-[15px] leading-relaxed text-muted">
          Connect custom REST APIs and JSON feeds with Keychain headers or query-parameter keys,
          automatic field mapping, RSS/Atom feeds, and the Push Data to Widget Source Apple
          Shortcuts action. GitHub PATs, Notion integrations, and similar read-only tokens stay in
          iOS Keychain — never in widget specs, never in backups, never on our servers.
        </p>
        <div className="mt-6 flex flex-wrap gap-2">
          <Sticker tone="ink">GITHUB PAT · KEYCHAIN</Sticker>
          <Sticker>NOTION · KEYCHAIN</Sticker>
          <Sticker>+ LINEAR / STRIPE / HOME ASSISTANT</Sticker>
        </div>
      </section>

      {/* Remote MCP ink band */}
      <section className="bg-ink text-white">
        <div className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
          <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-brandlime">CHAPTER 03</p>
          <h2 className="mt-3 max-w-2xl text-3xl font-black tracking-[-0.02em] sm:text-4xl">
            Remote MCP data sources (Available Now) — stateless, read-only.
          </h2>
          <div className="mt-8 grid gap-8 lg:grid-cols-12">
            <div className="rounded-[24px] border border-white/12 bg-black/30 p-6 font-mono text-[13px] leading-relaxed lg:col-span-7">
              <p className="text-brandlime">POST https://mcp.myserver.dev/mcp</p>
              <p className="mt-3 text-white/60"># JSON-RPC 2.0 · Streamable HTTP · Bearer auth · 8s timeout</p>
              <p className="text-white/85">
                {"{ \"jsonrpc\": \"2.0\", \"id\": \"1\", \"method\": \"tools/list\", \"params\": {} }"}
              </p>
              <div className="mt-5 flex flex-wrap gap-2 font-sans">
                <span className="rounded-lg bg-white/10 px-2.5 py-1 font-mono text-[12px] font-semibold">get_repo_prs()</span>
                <span className="rounded-lg bg-white/10 px-2.5 py-1 font-mono text-[12px] font-semibold">list_issues()</span>
                <span className="rounded-lg bg-white/10 px-2.5 py-1 font-mono text-[12px] font-semibold">get_deploy_status()</span>
              </div>
            </div>
            <div className="space-y-4 text-[15px] leading-relaxed text-white/75 lg:col-span-5">
              <p>
                No persistent sockets — they get killed in the widget extension anyway.
                Each refresh is one short POST, truncated to 4,000 characters so the
                ~30&nbsp;MB extension stays well within budget.
              </p>
              <p>
                <strong className="text-white">Read-only is enforced before any request sends:</strong>{" "}
                with Read-Only on, mutating tools are blocked outright. Test Connection shows
                discovered tools and an inline status — timeouts keep your last good data.
              </p>
              <div className="flex flex-wrap gap-2 pt-1">
                <span className="inline-flex rounded-full bg-success-soft px-3.5 py-1.5 font-mono text-[11px] font-bold tracking-wider text-emerald-300">
                  READ-ONLY: ON
                </span>
                <span className="inline-flex rounded-full border border-white/20 px-3.5 py-1.5 font-mono text-[11px] font-bold tracking-wider text-white/80">
                  + ADD REST / RSS / MCP
                </span>
              </div>
            </div>
          </div>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <ChapterLabel index="04" title="When limits hit, widgets stay calm" />
        <div className="mt-10 grid gap-4 md:grid-cols-3">
          {[
            ["429 · Rate limit", "Badge + Retry / Fix in Studio. Previous valid snapshot keeps showing — never a blank widget."],
            ["Timeout > 8s", "MCP/REST refreshes fail soft to cached data. No crashes, no SIGKILL roulette."],
            ["Locked HealthKit", "Reads defer silently until unlock, then update. Cadence is forced to “When Unlocked” for safety."],
          ].map(([t, b]) => (
            <div key={t} className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <h3 className="text-lg font-bold tracking-tight">{t}</h3>
              <p className="mt-2 text-sm leading-relaxed text-muted">{b}</p>
            </div>
          ))}
        </div>
        <div className="mt-10 flex flex-wrap gap-3">
          <PrimaryPill href="/gallery/remote-mcp-ops/">See the MCP template →</PrimaryPill>
          <PrimaryPill href="/byok/" className="bg-ink hover:bg-black">
            AI keys, separately →
          </PrimaryPill>
        </div>
        <p className="mt-6 text-sm text-muted">
          Troubleshooting a connection?{" "}
          <Link href="/support/faq/" className="font-semibold text-accent-text hover:underline">
            FAQ: Offline &amp; Errors →
          </Link>
        </p>
      </section>
    </main>
  );
}
