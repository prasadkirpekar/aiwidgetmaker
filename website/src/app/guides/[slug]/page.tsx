import type { Metadata } from "next";
import Link from "next/link";
import fs from "fs";
import path from "path";
import { notFound } from "next/navigation";
import { Breadcrumb, ClosingCTA, MosaicStrip, Sticker } from "@/components/mosaic";
import { JsonLd } from "@/components/JsonLd";
import {
  CopyTextButton,
  GuidePromptGrid,
  GuideShowcaseGrid,
  GuideWidgetPreview,
} from "@/components/GuideBlocks";
import {
  collectGuideTemplateIds,
  GUIDE_BY_SLUG,
  GUIDE_FORMAT_LABEL,
  GUIDES,
  type GuideBlock,
  type GuideFormat,
} from "@/data/guides";
import type { CatalogTemplate } from "@/data/catalog";
import { pageMeta, SITE_URL } from "@/lib/seo";

let cachedCatalogMap: Map<string, CatalogTemplate> | null = null;
function getCatalogMap(): Map<string, CatalogTemplate> {
  if (cachedCatalogMap) return cachedCatalogMap;
  const p = path.join(process.cwd(), "public", "data", "templates.json");
  const rows = JSON.parse(fs.readFileSync(p, "utf8")) as CatalogTemplate[];
  cachedCatalogMap = new Map(rows.map((r) => [r.id, r]));
  return cachedCatalogMap;
}

const FORMAT_TONE: Record<GuideFormat, "blue" | "lime" | "ink" | "surface"> = {
  "how-to": "blue",
  comparison: "ink",
  showcase: "lime",
  cookbook: "lime",
  playbook: "surface",
};

export function generateStaticParams() {
  return GUIDES.map((g) => ({ slug: g.slug }));
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const guide = GUIDE_BY_SLUG.get(slug);
  if (!guide) return { title: "Guide not found" };
  return pageMeta({
    title: guide.title,
    description: guide.description,
    path: `/guides/${guide.slug}/`,
  });
}

function renderBlock(block: GuideBlock, idx: number, tplMap: Map<string, CatalogTemplate>) {
  switch (block.type) {
    case "prose":
      return (
        <div key={idx} className="space-y-4 text-[16px] leading-relaxed text-muted">
          {block.paragraphs.map((p) => (
            <p key={p}>{p}</p>
          ))}
        </div>
      );

    case "bullets":
      return (
        <ul key={idx} className="mt-4 space-y-2.5 text-[15px] leading-relaxed text-foreground/90">
          {block.items.map((item) => (
            <li
              key={item}
              className="flex items-start gap-2.5 rounded-2xl border border-border bg-surface px-4 py-3"
            >
              <span className="mt-0.5 font-bold text-accent-text" aria-hidden="true">→</span>
              <span>{item}</span>
            </li>
          ))}
        </ul>
      );

    case "steps":
      return (
        <ol key={idx} className="mt-5 space-y-4">
          {block.steps.map((step, i) => (
            <li
              key={step.title}
              className="flex gap-4 rounded-[24px] border border-border bg-surface p-5 shadow-sm sm:p-6"
            >
              <span className="ghost-num shrink-0 text-4xl font-black leading-none sm:text-5xl">
                0{i + 1}
              </span>
              <div className="min-w-0">
                <h3 className="text-lg font-bold tracking-tight text-foreground">{step.title}</h3>
                <p className="mt-1.5 text-[15px] leading-relaxed text-muted">{step.body}</p>
                {step.tip && (
                  <p className="mt-2.5 rounded-xl bg-accent-soft px-3 py-2 text-xs font-medium text-accent-text">
                    <strong>Tip:</strong> {step.tip}
                  </p>
                )}
              </div>
            </li>
          ))}
        </ol>
      );

    case "callout": {
      const toneCls =
        block.tone === "warning"
          ? "border-amber-500/35 bg-amber-500/10"
          : block.tone === "tip"
            ? "border-success/30 bg-success-soft/50"
            : "border-accent/30 bg-accent-soft/60";
      return (
        <div key={idx} className={`mt-5 rounded-[24px] border p-5 sm:p-6 ${toneCls}`}>
          <p className="text-sm font-bold text-foreground">{block.title}</p>
          <p className="mt-1.5 text-sm leading-relaxed text-muted">{block.body}</p>
          {block.copyValue && (
            <div className="mt-4 flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-border bg-surface px-4 py-3">
              <code className="break-all font-mono text-sm font-bold text-accent-text">
                {block.copyValue}
              </code>
              <CopyTextButton text={block.copyValue} label={block.copyLabel || "Copy URL"} />
            </div>
          )}
          {block.ctaHref && block.ctaLabel && (
            <div className="mt-4">
              {block.ctaHref.startsWith("http") ? (
                <a
                  href={block.ctaHref}
                  className="inline-flex min-h-10 items-center rounded-full bg-ink px-5 text-xs font-bold text-white transition hover:opacity-90"
                >
                  {block.ctaLabel}
                </a>
              ) : (
                <Link
                  href={block.ctaHref}
                  className="inline-flex min-h-10 items-center rounded-full bg-ink px-5 text-xs font-bold text-white transition hover:opacity-90"
                >
                  {block.ctaLabel}
                </Link>
              )}
            </div>
          )}
        </div>
      );
    }

    case "table":
      return (
        <div key={idx} className="mt-5">
          {/* Mobile stacked cards */}
          <div className="space-y-3 md:hidden">
            {block.rows.map((r) => (
              <div key={r.label} className="rounded-2xl border border-border bg-surface p-4">
                <p className="text-sm font-bold text-foreground">{r.label}</p>
                <dl className="mt-2 space-y-1.5 text-xs">
                  {block.columns.map((col, ci) => (
                    <div key={col} className="flex justify-between gap-3">
                      <dt className="font-semibold text-muted">{col}</dt>
                      <dd className="text-right text-foreground">{r.values[ci] ?? "—"}</dd>
                    </div>
                  ))}
                </dl>
              </div>
            ))}
          </div>

          {/* Desktop table */}
          <div className="hidden overflow-hidden rounded-[24px] border border-border bg-surface shadow-sm md:block">
            <table className="w-full text-left text-sm">
              <thead className="border-b border-border bg-surface-2/60">
                <tr>
                  <th scope="col" className="px-5 py-3.5 font-bold text-foreground">
                    {block.rowHeader || "Feature"}
                  </th>
                  {block.columns.map((col) => (
                    <th key={col} scope="col" className="px-5 py-3.5 font-bold text-foreground">
                      {col}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {block.rows.map((r) => (
                  <tr key={r.label} className="border-b border-border last:border-b-0">
                    <th scope="row" className="px-5 py-3.5 font-semibold text-foreground">
                      {r.label}
                    </th>
                    {block.columns.map((col, ci) => (
                      <td key={col} className="px-5 py-3.5 text-muted">
                        {r.values[ci] ?? "—"}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          {block.caption && (
            <p className="mt-2.5 font-mono text-[11px] font-semibold tracking-wide text-muted">
              {block.caption}
            </p>
          )}
        </div>
      );

    case "widget": {
      const tpl = tplMap.get(block.templateId);
      if (!tpl) return null;
      return (
        <GuideWidgetPreview
          key={idx}
          template={tpl}
          caption={block.caption}
          showSizeSwitcher={block.showSizeSwitcher}
        />
      );
    }

    case "widgetGrid": {
      const resolved = block.items
        .map((it) => {
          const tpl = tplMap.get(it.templateId);
          return tpl ? { template: tpl, badge: it.badge, bestFor: it.bestFor } : null;
        })
        .filter((x): x is NonNullable<typeof x> => x !== null);
      if (resolved.length === 0) return null;
      return <GuideShowcaseGrid key={idx} items={resolved} />;
    }

    case "prompts": {
      const resolved = block.items
        .map((it) => {
          const tpl = tplMap.get(it.templateId);
          return tpl
            ? { template: tpl, tag: it.tag, title: it.title, prompt: it.prompt, tip: it.tip }
            : null;
        })
        .filter((x): x is NonNullable<typeof x> => x !== null);
      if (resolved.length === 0) return null;
      return <GuidePromptGrid key={idx} items={resolved} />;
    }
  }
}

export default async function GuideDetailPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const guide = GUIDE_BY_SLUG.get(slug);
  if (!guide) notFound();

  const fullMap = getCatalogMap();
  const neededIds = collectGuideTemplateIds(guide);
  const tplMap = new Map<string, CatalogTemplate>();
  for (const id of neededIds) {
    const t = fullMap.get(id);
    if (t) tplMap.set(id, t);
  }

  const nextGuides = GUIDES.filter((g) => g.slug !== guide.slug).slice(0, 3);

  const schema: Array<Record<string, unknown>> = [
    {
      "@context": "https://schema.org",
      "@type": "Article",
      headline: guide.title,
      description: guide.description,
      datePublished: guide.updated,
      dateModified: guide.updated,
      author: { "@type": "Organization", name: "AI Widget Maker", url: `${SITE_URL}/` },
      publisher: {
        "@type": "Organization",
        name: "AI Widget Maker",
        logo: { "@type": "ImageObject", url: `${SITE_URL}/images/app-icon.png` },
      },
      mainEntityOfPage: `${SITE_URL}/guides/${guide.slug}/`,
      image: `${SITE_URL}/images/og-cover.png`,
    },
    {
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: "Home", item: `${SITE_URL}/` },
        { "@type": "ListItem", position: 2, name: "Guides", item: `${SITE_URL}/guides/` },
        { "@type": "ListItem", position: 3, name: guide.shortTitle, item: `${SITE_URL}/guides/${guide.slug}/` },
      ],
    },
  ];

  if (guide.faqs && guide.faqs.length > 0) {
    schema.push({
      "@context": "https://schema.org",
      "@type": "FAQPage",
      mainEntity: guide.faqs.map((f) => ({
        "@type": "Question",
        name: f.q,
        acceptedAnswer: { "@type": "Answer", text: f.a },
      })),
    });
  }

  return (
    <main className="flex-1">
      <JsonLd data={schema} />
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "HOME", href: "/" },
            { label: "GUIDES", href: "/guides/" },
            { label: GUIDE_FORMAT_LABEL[guide.format].toUpperCase() },
          ]}
        />
        <div className="mt-8 max-w-3xl">
          <div className="flex flex-wrap items-center gap-2">
            <Sticker tone={FORMAT_TONE[guide.format]}>
              {GUIDE_FORMAT_LABEL[guide.format].toUpperCase()}
            </Sticker>
            <Sticker>{guide.readTime.toUpperCase()}</Sticker>
            <Sticker>UPDATED {guide.updated}</Sticker>
          </div>
          <h1 className="mt-5 text-[38px] font-black leading-[1.08] tracking-[-0.03em] text-foreground sm:text-5xl lg:text-6xl">
            {guide.title}
          </h1>
          <p className="mt-4 max-w-2xl text-lg leading-relaxed text-muted">{guide.description}</p>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-12 sm:px-6 sm:py-16">
        <div className="grid gap-10 lg:grid-cols-[230px_1fr] lg:items-start">
          {/* Sticky desktop TOC */}
          <aside className="hidden lg:sticky lg:top-28 lg:block">
            <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">
              ON THIS PAGE
            </p>
            <ul className="mt-3 space-y-2 border-l-2 border-border pl-4 text-sm font-medium text-muted">
              <li>
                <a href="#tldr" className="transition hover:text-foreground">
                  {guide.tldr.label}
                </a>
              </li>
              {guide.verdict && (
                <li>
                  <a href="#verdict" className="transition hover:text-foreground">
                    Quick verdict
                  </a>
                </li>
              )}
              {guide.sections.map((s) => (
                <li key={s.id}>
                  <a href={`#${s.id}`} className="transition hover:text-foreground">
                    {s.heading}
                  </a>
                </li>
              ))}
              {guide.faqs && guide.faqs.length > 0 && (
                <li>
                  <a href="#faq" className="transition hover:text-foreground">
                    FAQ
                  </a>
                </li>
              )}
            </ul>
          </aside>

          {/* Main guide body */}
          <article className="min-w-0 max-w-3xl">
            {/* TL;DR box */}
            <div id="tldr" className="rounded-[26px] border border-border bg-surface p-6 shadow-sm sm:p-7">
              <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">
                {guide.tldr.label}
              </p>
              <p className="mt-2 text-[16px] leading-relaxed text-foreground">{guide.tldr.body}</p>
              {guide.tldr.meta && (
                <div className="mt-4 flex flex-wrap gap-2">
                  {guide.tldr.meta.map((m) => (
                    <span
                      key={m}
                      className="rounded-full bg-surface-2 px-3 py-1 font-mono text-[11px] font-semibold text-muted"
                    >
                      {m}
                    </span>
                  ))}
                </div>
              )}
            </div>

            {/* Comparison Verdict Card */}
            {guide.verdict && (
              <div id="verdict" className="mt-6 grid gap-4 sm:grid-cols-2">
                <div className="rounded-[24px] border-2 border-accent/40 bg-surface p-5 shadow-sm">
                  <h2 className="text-lg font-black tracking-tight text-foreground">
                    {guide.verdict.pickA.name}
                  </h2>
                  <p className="mt-0.5 text-xs font-semibold text-accent-text">
                    {guide.verdict.pickA.subtitle}
                  </p>
                  <ul className="mt-3 space-y-2 text-sm text-muted">
                    {guide.verdict.pickA.points.map((pt) => (
                      <li key={pt} className="flex items-start gap-2">
                        <span className="mt-0.5 text-success" aria-hidden="true">✓</span>
                        <span>{pt}</span>
                      </li>
                    ))}
                  </ul>
                </div>
                <div className="rounded-[24px] border border-border bg-surface p-5 shadow-sm">
                  <h2 className="text-lg font-black tracking-tight text-foreground">
                    {guide.verdict.pickB.name}
                  </h2>
                  <p className="mt-0.5 text-xs font-semibold text-muted">
                    {guide.verdict.pickB.subtitle}
                  </p>
                  <ul className="mt-3 space-y-2 text-sm text-muted">
                    {guide.verdict.pickB.points.map((pt) => (
                      <li key={pt} className="flex items-start gap-2">
                        <span className="mt-0.5 text-muted" aria-hidden="true">•</span>
                        <span>{pt}</span>
                      </li>
                    ))}
                  </ul>
                </div>
              </div>
            )}

            {/* Content sections */}
            <div className="mt-12 space-y-12">
              {guide.sections.map((section) => (
                <section key={section.id} id={section.id}>
                  <h2 className="text-2xl font-black tracking-tight text-foreground sm:text-3xl">
                    {section.heading}
                  </h2>
                  <div className="mt-4">
                    {section.blocks.map((block, bi) => renderBlock(block, bi, tplMap))}
                  </div>
                </section>
              ))}
            </div>

            {/* FAQ Accordion */}
            {guide.faqs && guide.faqs.length > 0 && (
              <section id="faq" className="mt-14">
                <h2 className="text-2xl font-black tracking-tight text-foreground sm:text-3xl">
                  Frequently asked questions
                </h2>
                <div className="mt-5 space-y-3">
                  {guide.faqs.map((faq) => (
                    <details
                      key={faq.q}
                      className="rounded-[22px] border border-border bg-surface px-5 py-4 shadow-sm"
                    >
                      <summary className="flex cursor-pointer items-center justify-between gap-4 text-[15px] font-bold text-foreground">
                        <span>{faq.q}</span>
                        <span className="faq-chevron shrink-0 text-xl leading-none text-accent-text transition">
                          +
                        </span>
                      </summary>
                      <p className="mt-3 text-sm leading-relaxed text-muted">{faq.a}</p>
                    </details>
                  ))}
                </div>
              </section>
            )}

            {/* Keep Exploring */}
            <div className="mt-12 rounded-[24px] border border-border bg-surface p-6">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                KEEP EXPLORING
              </p>
              <div className="mt-4 flex flex-wrap gap-2.5">
                {guide.relatedLinks.map((l) => (
                  <Link
                    key={l.href}
                    href={l.href}
                    className="rounded-full border border-border bg-background px-4 py-2 text-sm font-semibold text-foreground transition hover:border-accent/50 hover:text-accent-text"
                  >
                    {l.label} →
                  </Link>
                ))}
              </div>
            </div>
          </article>
        </div>
      </section>

      {/* Next Guides */}
      <section className="border-t border-border bg-surface">
        <div className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6">
          <div className="flex flex-wrap items-end justify-between gap-3">
            <h2 className="text-2xl font-black tracking-tight">More guides</h2>
            <Link href="/guides/" className="text-sm font-bold text-accent-text hover:underline">
              All {GUIDES.length} guides →
            </Link>
          </div>
          <div className="mt-6 grid gap-5 sm:grid-cols-3">
            {nextGuides.map((g) => (
              <Link
                key={g.slug}
                href={`/guides/${g.slug}/`}
                className="group flex flex-col rounded-[24px] border border-border bg-background p-5 shadow-sm transition hover:border-accent/40"
              >
                <span className="font-mono text-[10px] font-bold uppercase tracking-wider text-accent-text">
                  {GUIDE_FORMAT_LABEL[g.format]} · {g.readTime}
                </span>
                <p className="mt-2 font-bold tracking-tight text-foreground group-hover:text-accent-text">
                  {g.shortTitle} →
                </p>
                <p className="mt-1 line-clamp-2 text-sm text-muted">{g.description}</p>
              </Link>
            ))}
          </div>
          <div className="mt-12">
            <ClosingCTA
              title="Build your custom widget today"
              sub="iPhone & iPad · Describe a widget in a sentence · Zero subscriptions."
              secondaryHref="/gallery/"
              secondaryLabel="Browse 142 templates →"
            />
          </div>
        </div>
      </section>
    </main>
  );
}
