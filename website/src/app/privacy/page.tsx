import type { Metadata } from "next";
import Link from "next/link";
import { SUPPORT_EMAIL } from "@/data/content";
import { Breadcrumb, MosaicStrip, Sticker } from "@/components/mosaic";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Privacy Policy",
  description:
    "How AI Widget Maker handles prompts, 24-hour MCP widget imports, Sign in with Apple, Keychain BYOK keys, and on-device Calendar data.",
  path: "/privacy/",
});

const SECTIONS = [
  {
    id: "keychain",
    n: "01",
    title: "Keychain & Local Storage",
    body: "Your Own API Keys (for Anthropic, Google Gemini, or OpenAI) are stored exclusively in your device's iOS Keychain with a shared app-group access scope. Widget layouts and snapshots are stored locally on your device inside the app's App Group container. Your saved API keys never touch our servers.",
  },
  {
    id: "ai-consent",
    n: "02",
    title: "AI Requests & Explicit Consent",
    body: "Before any widget prompt is sent to an AI service, AI Widget Maker asks for your explicit consent. When using Widget AI (Credits), your widget prompts and generated layouts are processed by our Widget AI service (hosted on Cloudflare Workers and routed through Cloudflare AI Gateway to Google Gemini or OpenAI) and may be cached or logged anonymously to speed up responses and improve widget quality. Personal Apple Calendar/Reminders data and your own API keys are never stored. When using Your Own API Key, your saved API key stays exclusively in your iOS Keychain and never touches our servers: our server checks widget requests for layout validity without storing your BYOK prompts or outputs, and your iPhone sends provider calls directly to your chosen provider (Anthropic, Google Gemini, OpenAI, or your custom endpoint) using your Keychain key. You can choose to stay offline anytime and use templates and manual customization instead.",
  },
  {
    id: "account",
    n: "03",
    title: "Sign in with Apple & Credit Accounts",
    body: "Using hosted Widget AI or purchasing consumable credit packs uses Sign in with Apple with an anonymous account identifier only — we do not request your name or email address. We store only your anonymous Apple ID, remaining credit balance, and verified Apple purchase transaction IDs so your credits stay synced across reinstalls and devices. You can permanently delete your Widget AI account and server credit balance anytime in Settings → Account → Delete Account.",
  },
  {
    id: "calendar",
    n: "04",
    title: "Apple Calendar & Reminders",
    body: "If you enable Apple Calendar & Reminders in Data Sources, access is read-only (EventKit) and stays private on your iPhone. Unlinked Calendar or Reminders data is never transmitted to external servers.",
  },
  {
    id: "imports-mcp",
    n: "05",
    title: "Temporary Widget Imports & Remote MCP",
    body: "When you create or edit a widget using our ChatGPT Plugin, Claude Connector, Google Gemini custom MCP endpoint (https://aiwidgetmaker.app/mcp), or the in-app \"Edit with ChatGPT / Claude\" action, the declarative widget layout and optional sample preview values are stored anonymously on Cloudflare D1 under a short-lived random ID and hashed edit token. Temporary records expire and are deleted automatically after 24 hours; once imported, your widget lives permanently on your iPhone. No personal Apple Calendar, Reminders, Health, location, or API key data is transmitted to the MCP/import server, and no executable code is ever downloaded or run.",
  },
  {
    id: "retention",
    n: "06",
    title: "Data Retention & Deletion",
    body: "We retain data only for as long as needed to provide the feature you requested, operate the service securely, or comply with applicable law. Specifically: (a) Temporary MCP & import widget drafts expire automatically 24 hours after creation (or 24 hours after the most recent update) and are deleted from Cloudflare D1; (b) Sign in with Apple account records, credit balances, verified purchase transaction IDs, and linked anonymized AI generation logs are retained while your account remains active and are permanently deleted immediately when you use Settings → Account → Delete Account in the iOS app; (c) On-device widgets, snapshots, templates, and iOS Keychain API keys stay exclusively on your device until you delete them or uninstall the app; (d) Support emails sent to support@aiwidgetmaker.app are retained only as long as necessary to resolve your inquiry and maintain basic support correspondence, then deleted upon request; (e) Website analytics data processed by Microsoft Clarity is retained according to Microsoft's standard retention policies for Clarity (up to 13 months for session and heatmap metrics). Third-party AI providers used in BYOK mode retain prompts under their own published privacy and retention policies.",
  },
  {
    id: "analytics",
    n: "07",
    title: "Analytics & Tracking",
    body: "The AI Widget Maker iOS app does not include third-party ad SDKs, cross-app tracking, data brokers, or behavioural analytics. This website uses Microsoft Clarity (first- and third-party cookies and similar technologies) to understand page usage, clicks, and scroll behavior through heatmaps and session metrics so we can improve the site; form submission emails are sent directly from your mail app. Browser storage is also used for your theme preference (System/Light/Dark). See Microsoft's Privacy Statement for details on how Clarity collects and processes data.",
  },
  {
    id: "contact",
    n: "08",
    title: "Contact",
    body: "Questions about privacy? Email us — a human on the app team replies. If you fork or self-host derived components, their handling follows your own deployment, not this policy.",
  },
];

export default function PrivacyPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "LEGAL", href: "/terms/" },
            { label: "PRIVACY" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <h1 className="text-[52px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl">
              Private by
              <br />
              <span className="rounded-[14px] bg-cobalt px-3 text-white">architecture.</span>
            </h1>
            <div className="mt-5 flex flex-wrap gap-2">
              <Sticker>LAST UPDATED · DECEMBER 24, 2026</Sticker>
              <Sticker tone="lime">NO TRACKING</Sticker>
              <Sticker tone="blue">KEYS NEVER LEAVE KEYCHAIN</Sticker>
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
            <div className="mt-8 rounded-[24px] bg-success-soft p-6">
              <h2 className="font-bold text-success">In one line</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">
                Your keys never touch our servers. Widget requests are checked by our server and not stored for BYOK.
              </p>
            </div>
            <p className="mt-5 text-sm text-muted">
              Also see:{" "}
              <Link href="/terms/" className="font-semibold text-accent-text hover:underline">Terms</Link>
              {" · "}
              <Link href="/byok/" className="font-semibold text-accent-text hover:underline">BYOK</Link>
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
