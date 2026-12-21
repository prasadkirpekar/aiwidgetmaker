import type { Metadata } from "next";
import { CHANGELOG } from "@/data/content";
import { Breadcrumb, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";
import { WaterWidget } from "@/components/widgets";

export const metadata: Metadata = {
  title: "What’s New",
  description:
    "AI Widget Maker changelog: Widget Studio, Template Gallery, BYOK providers, and data sources & Remote MCP.",
};

export default function ChangelogPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "WHAT’S NEW" }]} />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="What’s new"
              sub="Shipped milestones, honestly labelled — including the platform limits we design around rather than promise away."
            />
            <div className="mt-5">
              <Sticker tone="lime">V1.0 · CURRENT</Sticker>
            </div>
          </div>
          <div className="hidden rotate-1 lg:col-span-5 lg:block">
            <WaterWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-5xl px-4 py-16 sm:px-6">
        <ol className="relative space-y-14 border-l-2 border-border pl-8 sm:pl-12">
          {CHANGELOG.map((entry, i) => (
            <li key={entry.title} className="relative">
              <span
                aria-hidden="true"
                className={`absolute -left-[38px] top-1.5 h-4 w-4 rounded-full border-4 border-background sm:-left-[54px] ${
                  i === 0 ? "bg-accent" : "bg-surface-3"
                }`}
              />
              <p className="font-mono text-xs font-bold tracking-widest text-accent-text">
                {entry.version.toUpperCase()}
                {i === 0 && " · CURRENT"}
              </p>
              <h2 className="mt-1.5 text-2xl font-black tracking-tight sm:text-3xl">{entry.title}</h2>
              <p className="mt-2 max-w-2xl text-[15px] leading-relaxed text-muted">{entry.body}</p>
              <div className="mt-3.5 flex flex-wrap gap-2">
                {entry.chips.map((c) => (
                  <Sticker key={c}>{c.toUpperCase()}</Sticker>
                ))}
              </div>
            </li>
          ))}
        </ol>

        <div className="mt-16 rounded-[28px] border border-border bg-surface p-7 shadow-sm">
          <h2 className="text-lg font-bold tracking-tight">Honest limits, on the record</h2>
          <p className="mt-2 max-w-2xl text-sm leading-relaxed text-muted">
            Refresh stays Auto (iOS) / Hourly / Manual-Tap because WidgetKit budgets are real;
            Extra Large widgets are iPad-only; Health refreshes when unlocked. We’d rather
            ship smaller promises we keep than bigger ones iOS breaks.
          </p>
        </div>

        <div className="mt-10 flex flex-wrap gap-3">
          <PrimaryPill href="/download/">Get the current version →</PrimaryPill>
          <PrimaryPill href="/features/" className="bg-ink hover:bg-black">
            Explore features
          </PrimaryPill>
        </div>
      </section>
    </main>
  );
}
