import type { Metadata } from "next";
import Link from "next/link";
import { FAQ_GROUPS, SUPPORT_EMAIL } from "@/data/content";
import { Breadcrumb, MosaicStrip, PageTitle, PrimaryPill } from "@/components/mosaic";
import { JsonLd } from "@/components/JsonLd";
import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "FAQ — AI Widget Maker & Custom Widgets",
  description:
    "Answers about adding custom iPhone widgets, Widget AI credits, ChatGPT & Claude import, refresh limits, BYOK keys, and privacy.",
  path: "/support/faq/",
});

const FAQ_SCHEMA = {
  "@context": "https://schema.org",
  "@type": "FAQPage",
  mainEntity: FAQ_GROUPS.flatMap((g) =>
    g.items.map((item) => ({
      "@type": "Question",
      name: item.q,
      acceptedAnswer: {
        "@type": "Answer",
        text: item.a,
      },
    }))
  ),
};

export default function FaqPage() {
  return (
    <main className="flex-1">
      <JsonLd data={FAQ_SCHEMA} />
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "SUPPORT", href: "/support/" },
            { label: "FAQ" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <PageTitle
              title="Questions,"
              highlight="answered straight."
              sub="Grouped by what you're actually trying to do. If an answer mentions an iOS limit, that's Apple — we've designed around it honestly."
            />
          </div>
          <div className="hidden lg:col-span-4 lg:block" aria-hidden="true" />
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <div className="grid gap-12 lg:grid-cols-[260px_1fr]">
          <aside className="lg:sticky lg:top-36 lg:self-start">
            <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">INDEX</p>
            <ul className="mt-3 space-y-2">
              {FAQ_GROUPS.map((g) => (
                <li key={g.id}>
                  <a
                    href={`#${g.id}`}
                    className="inline-flex min-h-10 items-center rounded-full border border-border bg-surface px-4 text-sm font-semibold shadow-sm transition hover:border-accent hover:text-accent-text"
                  >
                    {g.title}
                  </a>
                </li>
              ))}
            </ul>
            <div className="mt-8 rounded-[24px] bg-ink p-6 text-white">
              <h2 className="font-bold tracking-tight">Still need help?</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-white/70">
                Email us with your widget name and what you expected to happen.
              </p>
              <a
                href={`mailto:${SUPPORT_EMAIL}`}
                className="mt-4 inline-flex min-h-10 w-full items-center justify-center rounded-full bg-brandlime px-3 text-xs font-bold text-limeink transition hover:opacity-90"
              >
                {SUPPORT_EMAIL}
              </a>
            </div>
          </aside>

          <div className="space-y-16">
            {FAQ_GROUPS.map((group, gi) => (
              <section key={group.id} id={group.id} aria-label={group.title}>
                <div className="flex items-end gap-3">
                  <span className="ghost-num text-6xl font-black leading-none" aria-hidden="true">
                    {String(gi + 1).padStart(2, "0")}
                  </span>
                  <h2 className="pb-1 text-2xl font-black tracking-tight sm:text-3xl">{group.title}</h2>
                </div>
                <div className="mt-6 space-y-3">
                  {group.items.map((item, ii) => (
                    <details
                      key={item.q}
                      className="group rounded-[24px] border border-border bg-surface shadow-sm"
                      open={gi === 0 && ii === 0}
                    >
                      <summary className="flex cursor-pointer items-center justify-between gap-4 rounded-[24px] px-6 py-5 text-left">
                        <span className="text-[16px] font-bold tracking-tight">{item.q}</span>
                        <span
                          aria-hidden="true"
                          className="faq-chevron flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-surface-2 text-lg font-bold text-accent-text transition-transform"
                        >
                          +
                        </span>
                      </summary>
                      <p className="px-6 pb-6 text-[15px] leading-relaxed text-muted">{item.a}</p>
                    </details>
                  ))}
                </div>
              </section>
            ))}

            <div className="flex flex-wrap items-center justify-between gap-5 rounded-[28px] bg-brandlime p-8 text-limeink">
              <h2 className="text-2xl font-black tracking-tight">Didn’t find your answer?</h2>
              <div className="flex flex-wrap gap-3">
                <PrimaryPill href="/contact/" className="bg-ink hover:bg-black">
                  Contact us →
                </PrimaryPill>
                <PrimaryPill href="/support/" className="bg-white text-limeink hover:bg-white/85">
                  Support hub
                </PrimaryPill>
              </div>
            </div>
            <p className="text-sm text-muted">
              Related:{" "}
              <Link href="/widgets/" className="font-semibold text-accent-text hover:underline">Sizes &amp; Home Screen guide</Link>
              {" · "}
              <Link href="/byok/" className="font-semibold text-accent-text hover:underline">BYOK providers</Link>
              {" · "}
              <Link href="/privacy/" className="font-semibold text-accent-text hover:underline">Privacy Policy</Link>
            </p>
          </div>
        </div>
      </section>
    </main>
  );
}
