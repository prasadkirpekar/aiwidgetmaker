import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { TEMPLATES, type Template } from "@/data/content";
import { TemplateWidget } from "@/components/interactive";
import { Breadcrumb, MosaicStrip, PrimaryPill, Sticker } from "@/components/mosaic";

const KIND_LABEL: Record<Template["kind"], string> = {
  water: "Adaptive surface · blue ring",
  pickleball: "Lime surface",
  meeting: "Cobalt surface",
  countdown: "Berry surface",
  github: "Adaptive · GitHub PAT",
  mcp: "Adaptive · Remote MCP",
  health: "Adaptive · Apple Health",
  run: "Adaptive · Open-Meteo",
};

export function generateStaticParams() {
  return TEMPLATES.map((t) => ({ slug: t.slug }));
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const t = TEMPLATES.find((x) => x.slug === slug);
  if (!t) return { title: "Template not found" };
  return {
    title: `${t.title} Template`,
    description: `${t.desc} Free offline template for AI Widget Maker — use as-is or customize in the Studio.`,
  };
}

export default async function TemplateDetailPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const template = TEMPLATES.find((t) => t.slug === slug);
  if (!template) notFound();

  const related = TEMPLATES.filter((t) => t.slug !== slug).slice(0, 3);

  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "GALLERY", href: "/gallery/" },
            { label: template.title.toUpperCase() },
          ]}
        />
        <div className="mt-8 grid items-center gap-10 lg:grid-cols-12">
          <div className="lg:col-span-6">
            <h1 className="text-[48px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl">
              {template.title}
            </h1>
            <p className="mt-4 max-w-md text-lg leading-relaxed text-muted">{template.desc}</p>
            <div className="mt-5 flex flex-wrap gap-2">
              <Sticker tone="lime">FREE · LOCAL</Sticker>
              <Sticker>SIZES S / M / L</Sticker>
              <Sticker tone="blue">{KIND_LABEL[template.kind].toUpperCase()}</Sticker>
              <Sticker>NO DATA LEAVES PHONE (LOCAL)</Sticker>
            </div>
            <div className="mt-7 flex flex-wrap gap-3">
              <PrimaryPill href="/download/">Use Template — Free</PrimaryPill>
              <PrimaryPill href="/studio/" className="bg-ink hover:bg-black">
                Customize in Studio
              </PrimaryPill>
            </div>
          </div>
          <div className="lg:col-span-6">
            <div className="mx-auto max-w-md rotate-1">
              <TemplateWidget kind={template.kind} />
            </div>
            <p className="mt-3 text-center font-mono text-[11px] font-bold tracking-wider text-muted">
              ↑ LIVE PREVIEW — GO ON, TAP IT
            </p>
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6">
        <div className="grid gap-12 lg:grid-cols-[240px_1fr]">
          <div className="lg:sticky lg:top-36 lg:self-start">
            <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">
              INSIDE THIS TEMPLATE
            </p>
            <ul className="mt-3 space-y-2 text-sm font-semibold">
              <li><a className="hover:text-accent-text" href="#prompt">01 · The prompt that built it</a></li>
              <li><a className="hover:text-accent-text" href="#binds">02 · What it binds</a></li>
              <li><a className="hover:text-accent-text" href="#surfaces">03 · Sizes &amp; surfaces</a></li>
              <li><a className="hover:text-accent-text" href="#customize">04 · Make it yours</a></li>
            </ul>
          </div>

          <div className="space-y-14">
            <article id="prompt">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">01</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">The prompt that built it</h2>
              <blockquote className="mt-4 rounded-[24px] border border-border bg-surface p-6 text-lg leading-relaxed shadow-sm">
                “{template.prompt}”
                <footer className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                  VALIDATED SPEC · DEPTH ≤ 6 · NODES ≤ 40 · TYPE ≥ 11PT
                </footer>
              </blockquote>
            </article>

            <article id="binds">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">02</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">What it binds</h2>
              <ul className="mt-4 space-y-2.5">
                {template.binds.map((b) => (
                  <li
                    key={b}
                    className="flex items-center gap-3 rounded-full border border-border bg-surface px-5 py-3 text-[15px] font-medium shadow-sm"
                  >
                    <span className="text-success" aria-hidden="true">✓</span> {b}
                  </li>
                ))}
              </ul>
              <p className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                READ-ONLY BY DEFAULT · CACHED SNAPSHOT WHEN LIMITS HIT
              </p>
            </article>

            <article id="surfaces">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">03</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">Sizes &amp; surfaces</h2>
              <p className="mt-3 max-w-xl text-[15px] leading-relaxed text-muted">
                Pin it Small (2×2), Medium (4×2), or Large (4×4) — plus Lock Screen
                accessories where the layout fits. Preview Default, Dark, and Tinted
                surfaces in the app before you pin anything; brand colours keep their
                identity in all three.
              </p>
              <Link href="/widgets/" className="mt-3 inline-block text-sm font-bold text-accent-text hover:underline">
                See true-scale sizes →
              </Link>
            </article>

            <article id="customize">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">04</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">Make it yours</h2>
              <ol className="mt-4 max-w-xl list-decimal space-y-2 pl-5 text-[15px] leading-relaxed text-muted">
                <li>Tap <strong className="text-foreground">Customize</strong> — it opens in the Studio with its prompt pre-filled.</li>
                <li>Ask for changes in plain English: larger text, a different goal, a new palette, a connected source.</li>
                <li>Pin the result from the widget picker — your original template stays untouched in the Gallery.</li>
              </ol>
            </article>
          </div>
        </div>
      </section>

      <section className="border-t border-border bg-surface">
        <div className="mx-auto w-full max-w-7xl px-4 py-14 sm:px-6">
          <div className="flex flex-wrap items-end justify-between gap-3">
            <h2 className="text-2xl font-black tracking-tight">Related templates</h2>
            <Link href="/gallery/" className="text-sm font-bold text-accent-text hover:underline">
              All templates →
            </Link>
          </div>
          <div className="mt-8 grid gap-6 sm:grid-cols-3">
            {related.map((t) => (
              <Link key={t.slug} href={`/gallery/${t.slug}/`} className="group block">
                <div className="transition-transform duration-200 group-hover:-rotate-1 group-hover:scale-[1.02]">
                  <TemplateWidget kind={t.kind} />
                </div>
                <p className="mt-3 font-bold tracking-tight group-hover:text-accent-text">{t.title} →</p>
                <p className="text-sm text-muted">{t.desc}</p>
              </Link>
            ))}
          </div>
        </div>
      </section>
    </main>
  );
}
