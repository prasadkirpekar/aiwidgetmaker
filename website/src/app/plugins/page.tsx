import type { Metadata } from "next";
import Link from "next/link";
import { Breadcrumb, ChapterLabel, ClosingCTA, MosaicStrip, PageTitle, Sticker } from "@/components/mosaic";
import { PluginExamples } from "@/components/PluginExamples";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Custom Widgets with ChatGPT, Claude & Gemini",
  description:
    "Build custom iPhone widgets inside ChatGPT, Claude, or Google Gemini using the assistant you already pay for — zero API keys needed.",
  path: "/plugins/",
});

const ASSISTANTS = [
  {
    name: "ChatGPT",
    badge: "PLUGIN",
    tone: "blue" as const,
    summary:
      "Design widgets right inside ChatGPT, preview how they look in Small, Medium, or Large, and tap once to add them to your iPhone.",
    steps: [
      "Open Settings → Apps & Connectors (Developer Mode) in ChatGPT.",
      "Add Name: AI Widget Maker · URL: https://aiwidgetmaker.app/mcp · Auth: None.",
      "Ask for any widget — tap the link it gives you on your iPhone.",
    ],
    href: "https://aiwidgetmaker.app/chatgpt",
    cta: "Add to ChatGPT →",
  },
  {
    name: "Claude",
    badge: "CONNECTOR",
    tone: "lime" as const,
    summary:
      "Add AI Widget Maker to Claude on web or desktop with zero logins and zero API keys — tweak your widget in chat and the same link updates.",
    steps: [
      "Open Settings → Connectors → Add custom connector in Claude.",
      "Add Name: AI Widget Maker · URL: https://aiwidgetmaker.app/mcp · Auth: None.",
      "Ask for a widget, then tap the link to open it on your iPhone.",
    ],
    href: "https://aiwidgetmaker.app/claude",
    cta: "Add to Claude →",
  },
  {
    name: "Google Gemini",
    badge: "CUSTOM SETUP",
    tone: "ink" as const,
    summary:
      "Google doesn't have a public connector directory yet, so you can connect manually in Gemini Enterprise, Gemini CLI, or custom tool settings.",
    steps: [
      "Copy https://aiwidgetmaker.app/mcp (Auth: None) or install the CLI extension.",
      "Add it in ~/.gemini/settings.json or Gemini Enterprise custom connections.",
      "Ask Gemini for a widget and open the returned link on iPhone.",
    ],
    href: "https://aiwidgetmaker.app/gemini",
    cta: "Gemini setup guide →",
  },
];

export default function PluginsPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "PLUGINS & CONNECTORS" }]} />
        <div className="mt-8 max-w-3xl">
          <PageTitle
            title="Build in ChatGPT,"
            highlight="Claude, or Gemini."
            sub="Use the AI assistant you already pay for. Describe a widget in chat, preview it live, and tap once to open it straight on your iPhone — zero API keys needed."
          />
          <div className="mt-5 flex flex-wrap gap-2">
            <Sticker tone="blue">CHATGPT PLUGIN</Sticker>
            <Sticker tone="lime">CLAUDE CONNECTOR</Sticker>
            <Sticker tone="ink">GEMINI CUSTOM SETUP</Sticker>
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="01" title="Connect your favorite assistant" />
        <div className="mt-10 grid gap-6 lg:grid-cols-3">
          {ASSISTANTS.map((a) => (
            <article
              key={a.name}
              className="flex flex-col rounded-[28px] border border-border bg-surface p-7 shadow-sm"
            >
              <div className="flex items-center justify-between gap-2">
                <h2 className="text-2xl font-black tracking-tight">{a.name}</h2>
                <Sticker tone={a.tone}>{a.badge}</Sticker>
              </div>
              <p className="mt-3 text-sm leading-relaxed text-muted">{a.summary}</p>
              <ol className="mt-5 space-y-2.5 text-sm leading-relaxed text-foreground/90">
                {a.steps.map((step, i) => (
                  <li key={step} className="flex gap-2.5">
                    <span className="font-mono text-xs font-bold text-accent-text">0{i + 1}</span>
                    <span>{step}</span>
                  </li>
                ))}
              </ol>
              <div className="mt-auto pt-6">
                <a
                  href={a.href}
                  className="inline-flex min-h-11 w-full items-center justify-center rounded-full bg-accent px-5 text-sm font-bold text-white transition hover:bg-accent-hover"
                >
                  {a.cta}
                </a>
              </div>
            </article>
          ))}
        </div>
      </section>

      <section className="bg-ink text-white">
        <div className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
          <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-brandlime">
            CHAPTER 02 · EFFORTLESS
          </p>
          <h2 className="mt-3 max-w-2xl text-3xl font-black tracking-[-0.02em] sm:text-4xl">
            One link. Zero API keys. Ready in seconds.
          </h2>
          <div className="mt-8 grid gap-6 lg:grid-cols-12">
            <div className="rounded-[24px] border border-white/12 bg-black/35 p-6 lg:col-span-7">
              <p className="font-mono text-xs font-semibold uppercase tracking-wider text-white/55">
                Connection link
              </p>
              <p className="mt-2 break-all font-mono text-base font-bold text-brandlime sm:text-lg">
                https://aiwidgetmaker.app/mcp
              </p>
              <p className="mt-4 text-sm leading-relaxed text-white/75">
                No account sign-in or password required. Paste it once, then ask for widgets just
                like you normally chat.
              </p>
            </div>
            <div className="space-y-4 text-[15px] leading-relaxed text-white/75 lg:col-span-5">
              <p>
                <strong className="text-white">One-tap to iPhone:</strong> every widget comes with
                a preview link that opens straight inside AI Widget Maker.
              </p>
              <p>
                <strong className="text-white">Tweak it right in chat:</strong> ask for a new
                color, size, or goal — the exact same link updates your widget in place.
              </p>
              <p>
                <strong className="text-white">Private &amp; temporary:</strong> share links
                expire automatically after 24 hours. Once saved, your widget lives permanently on
                your iPhone.
              </p>
            </div>
          </div>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="03" title="Try one right now" />
        <p className="mt-4 max-w-2xl text-[15px] leading-relaxed text-muted">
          Tap each live widget below to play with it — then copy the exact prompt straight into
          ChatGPT, Claude, or Gemini.
        </p>
        <PluginExamples />

        <details className="mt-12 rounded-[22px] border border-border bg-surface-2/60 p-5 text-sm text-muted">
          <summary className="cursor-pointer font-semibold text-foreground">
            For developers (CLI setup &amp; public schema)
          </summary>
          <div className="mt-4 space-y-3 font-mono text-xs leading-relaxed">
            <p className="text-foreground/80">
              Claude Code: <code>claude mcp add --transport http ai-widget-maker https://aiwidgetmaker.app/mcp</code>
            </p>
            <p className="text-foreground/80">
              Gemini CLI (<code>~/.gemini/settings.json</code>):{" "}
              <code>{`{ "mcpServers": { "ai-widget-maker": { "httpUrl": "https://aiwidgetmaker.app/mcp" } } }`}</code>
            </p>
            <p>
              Draft 2020-12 JSON Schema:{" "}
              <a
                href="https://api.aiwidgetmaker.app/v1/schema"
                className="text-accent-text underline"
                target="_blank"
                rel="noopener noreferrer"
              >
                https://api.aiwidgetmaker.app/v1/schema
              </a>
            </p>
          </div>
        </details>

        <div className="mt-12 rounded-[24px] border border-border bg-surface p-6">
          <p className="font-mono text-[11px] font-bold uppercase tracking-[0.18em] text-accent-text">
            Popular Guides
          </p>
          <div className="mt-4 grid gap-3 sm:grid-cols-3">
            {[
              {
                title: "Can ChatGPT make iPhone widgets?",
                sub: "One-URL setup & live walkthrough",
                href: "/guides/build-iphone-widgets-with-chatgpt/",
              },
              {
                title: "12 best Claude iOS widgets & prompts",
                sub: "Live previews you can tap right now",
                href: "/guides/best-claude-ios-widgets/",
              },
              {
                title: "Claude iOS widgets vs AI Widget Maker",
                sub: "Honest pricing & privacy breakdown",
                href: "/guides/claude-ios-widgets-vs-ai-widget-maker/",
              },
            ].map((g) => (
              <Link
                key={g.href}
                href={g.href}
                className="group rounded-2xl border border-border bg-surface-2/60 p-4 transition hover:border-accent"
              >
                <p className="text-sm font-bold text-foreground group-hover:text-accent-text">
                  {g.title}
                </p>
                <p className="mt-1 text-xs text-muted">{g.sub}</p>
              </Link>
            ))}
          </div>
        </div>

        <div className="mt-12">
          <ClosingCTA
            title="Ready to put your widget on your Home Screen?"
            sub="Free to download · iPhone & iPad · Zero subscriptions."
            secondaryHref="/studio/"
            secondaryLabel="Try Studio demo →"
          />
        </div>
      </section>
    </main>
  );
}
