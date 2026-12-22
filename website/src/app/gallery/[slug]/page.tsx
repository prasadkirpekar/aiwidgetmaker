import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import fs from "fs";
import path from "path";
import { APP_STORE_URL, TEMPLATES, type Template } from "@/data/content";
import { TemplateWidget } from "@/components/interactive";
import { WidgetSpecCard } from "@/components/WidgetSpecCard";
import { Breadcrumb, ClosingCTA, MosaicStrip, PageTitle, PrimaryPill, Sticker } from "@/components/mosaic";
import { JsonLd } from "@/components/JsonLd";
import { pageMeta, SITE_URL } from "@/lib/seo";
import {
  CATEGORY_HUB_BY_CATEGORY,
  CATEGORY_HUB_BY_SLUG,
  CATEGORY_HUBS,
  describeTemplateFeatures,
  prettifyFamily,
  prettifyTheme,
  sampleCustomizePrompt,
  type CatalogTemplate,
} from "@/data/catalog";

const KIND_LABEL: Record<Template["kind"], string> = {
  water: "Adaptive surface · blue ring",
  pickleball: "Lime surface",
  meeting: "Cobalt surface",
  countdown: "Berry surface",
  github: "Adaptive · GitHub PAT (Coming Soon)",
  mcp: "Adaptive · External MCP (Coming Soon)",
  health: "Adaptive · Apple Health (Coming Soon)",
  run: "Adaptive · Open-Meteo (Coming Soon)",
};

let cachedCatalog: CatalogTemplate[] | null = null;
function loadCatalog(): CatalogTemplate[] {
  if (cachedCatalog) return cachedCatalog;
  const p = path.join(process.cwd(), "public", "data", "templates.json");
  cachedCatalog = JSON.parse(fs.readFileSync(p, "utf8")) as CatalogTemplate[];
  return cachedCatalog;
}

export function generateStaticParams() {
  const catalog = loadCatalog();
  const seen = new Set<string>();
  const params: { slug: string }[] = [];
  for (const hub of CATEGORY_HUBS) {
    seen.add(hub.slug);
    params.push({ slug: hub.slug });
  }
  for (const t of catalog) {
    if (!seen.has(t.id)) {
      seen.add(t.id);
      params.push({ slug: t.id });
    }
  }
  for (const t of TEMPLATES) {
    if (!seen.has(t.slug)) params.push({ slug: t.slug });
  }
  return params;
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;

  const hub = CATEGORY_HUB_BY_SLUG.get(slug);
  if (hub) {
    return pageMeta({
      title: hub.headline,
      description: hub.description,
      path: `/gallery/${hub.slug}/`,
    });
  }

  const catItem = loadCatalog().find((x) => x.id === slug);
  if (catItem) {
    return pageMeta({
      title: `${catItem.title} — Custom iPhone Widget`,
      description: `${catItem.description} Try this interactive ${catItem.category.toLowerCase()} custom widget in Small, Medium, or Large on iPhone.`.slice(0, 160),
      path: `/gallery/${catItem.id}/`,
    });
  }

  const t = TEMPLATES.find((x) => x.slug === slug);
  if (!t) return { title: "Template not found" };
  return pageMeta({
    title: `${t.title} — Custom iPhone Widget`,
    description: `${t.desc} Customize this iPhone widget template with AI Widget Maker.`.slice(0, 160),
    path: `/gallery/${t.slug}/`,
  });
}

export default async function TemplateDetailPage({
  params,
}: {
  params: Promise<{ slug: string }>;
}) {
  const { slug } = await params;
  const catalog = loadCatalog();

  // 1. Crawlable category hub pages (e.g. /gallery/habits/)
  const hub = CATEGORY_HUB_BY_SLUG.get(slug);
  if (hub) {
    const items = catalog.filter((t) => t.category === hub.category);
    const hubSchema = [
      {
        "@context": "https://schema.org",
        "@type": "CollectionPage",
        name: hub.headline,
        description: hub.description,
        url: `${SITE_URL}/gallery/${hub.slug}/`,
        isPartOf: { "@type": "WebSite", name: "AI Widget Maker", url: `${SITE_URL}/` },
      },
      {
        "@context": "https://schema.org",
        "@type": "BreadcrumbList",
        itemListElement: [
          { "@type": "ListItem", position: 1, name: "Home", item: `${SITE_URL}/` },
          { "@type": "ListItem", position: 2, name: "Gallery", item: `${SITE_URL}/gallery/` },
          { "@type": "ListItem", position: 3, name: hub.category, item: `${SITE_URL}/gallery/${hub.slug}/` },
        ],
      },
    ];

    return (
      <main className="flex-1">
        <JsonLd data={hubSchema} />
        <MosaicStrip>
          <Breadcrumb
            items={[
              { label: "HOME", href: "/" },
              { label: "GALLERY", href: "/gallery/" },
              { label: hub.category.toUpperCase() },
            ]}
          />
          <div className="mt-8 max-w-3xl">
            <PageTitle title={hub.headline} sub={hub.intro} />
            <div className="mt-5 flex flex-wrap gap-2">
              <Sticker tone="lime">{items.length} LIVE WIDGETS</Sticker>
              <Sticker tone="blue">CUSTOMIZABLE IN ANY LANGUAGE</Sticker>
            </div>
            <nav aria-label="Other widget categories" className="mt-6 flex flex-wrap gap-2">
              {CATEGORY_HUBS.map((other) => (
                <Link
                  key={other.slug}
                  href={`/gallery/${other.slug}/`}
                  className={`rounded-full px-3.5 py-1.5 text-xs font-semibold transition ${
                    other.slug === hub.slug
                      ? "bg-accent text-white"
                      : "border border-border bg-surface text-muted hover:border-accent/50 hover:text-foreground"
                  }`}
                >
                  {other.category}
                </Link>
              ))}
            </nav>
          </div>
        </MosaicStrip>

        <section className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6 sm:py-16">
          <div className="grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
            {items.map((item) => {
              const fam =
                item.spec.showcaseFamily === "small" || item.spec.showcaseFamily === "large"
                  ? item.spec.showcaseFamily
                  : "medium";
              return (
                <article
                  key={item.id}
                  className="group flex flex-col overflow-hidden rounded-[26px] border border-border bg-surface shadow-sm transition hover:border-accent/40 hover:shadow-md"
                >
                  <div className="wallpaper flex min-h-[206px] items-center justify-center border-b border-border p-4">
                    <WidgetSpecCard
                      payload={{
                        id: item.id,
                        title: item.title,
                        spec: item.spec.spec,
                        initialSnapshot: item.spec.initialSnapshot,
                      }}
                      family={fam}
                      maxHeight={fam === "large" ? 210 : 176}
                      maxSmallScale={1.08}
                    />
                  </div>
                  <div className="flex flex-1 flex-col p-5">
                    <div className="flex items-center justify-between gap-2">
                      <span className="rounded-full bg-surface-2 px-2.5 py-0.5 font-mono text-[10px] font-bold uppercase tracking-wider text-muted">
                        {item.category}
                      </span>
                      <span className="font-mono text-[10px] font-semibold text-muted">
                        {prettifyFamily(fam)}
                      </span>
                    </div>
                    <h2 className="mt-3 text-lg font-bold tracking-tight text-foreground">
                      <Link
                        href={`/gallery/${item.id}/`}
                        className="transition group-hover:text-accent-text"
                      >
                        {item.title}
                      </Link>
                    </h2>
                    <p className="mt-1 line-clamp-2 text-sm leading-relaxed text-muted">
                      {item.description}
                    </p>
                  </div>
                </article>
              );
            })}
          </div>

          <div className="mt-14">
            <ClosingCTA
              title={`Build your own custom ${hub.category.toLowerCase()} widget`}
              sub="Describe it in any language inside AI Widget Maker, or import from ChatGPT, Claude & Gemini."
              secondaryHref="/plugins/"
              secondaryLabel="Use with ChatGPT & Claude →"
            />
          </div>
        </section>
      </main>
    );
  }

  // 2. All 142 enriched template detail SEO pages
  const catItem = catalog.find((t) => t.id === slug);
  if (catItem) {
    const inner = catItem.spec.spec || {};
    const fam =
      catItem.spec.showcaseFamily === "small" || catItem.spec.showcaseFamily === "large"
        ? catItem.spec.showcaseFamily
        : "medium";
    const themeLabel = prettifyTheme(String(inner.surfaceTheme || "adaptive"));
    const catHub = CATEGORY_HUB_BY_CATEGORY.get(catItem.category);
    const features = describeTemplateFeatures(inner);
    const samplePrompt = sampleCustomizePrompt(catItem.title, catItem.category, themeLabel);
    const related = catalog
      .filter((t) => t.id !== catItem.id && t.category === catItem.category)
      .slice(0, 3);

    const detailSchema = {
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: "Home", item: `${SITE_URL}/` },
        { "@type": "ListItem", position: 2, name: "Gallery", item: `${SITE_URL}/gallery/` },
        ...(catHub
          ? [{ "@type": "ListItem", position: 3, name: catItem.category, item: `${SITE_URL}/gallery/${catHub.slug}/` }]
          : []),
        {
          "@type": "ListItem",
          position: catHub ? 4 : 3,
          name: catItem.title,
          item: `${SITE_URL}/gallery/${catItem.id}/`,
        },
      ],
    };

    return (
      <main className="flex-1">
        <JsonLd data={detailSchema} />
        <MosaicStrip>
          <Breadcrumb
            items={[
              { label: "GALLERY", href: "/gallery/" },
              ...(catHub
                ? [{ label: catItem.category.toUpperCase(), href: `/gallery/${catHub.slug}/` }]
                : [{ label: catItem.category.toUpperCase() }]),
              { label: catItem.title.toUpperCase() },
            ]}
          />
          <div className="mt-8 grid items-center gap-10 lg:grid-cols-12">
            <div className="lg:col-span-6">
              <h1 className="text-[44px] font-black leading-[1.1] tracking-[-0.03em] sm:text-6xl">
                {catItem.title}
              </h1>
              <p className="mt-4 max-w-md text-lg leading-relaxed text-muted">
                {catItem.description}
              </p>
              <div className="mt-5 flex flex-wrap gap-2">
                <Sticker tone="blue">{catItem.category.toUpperCase()}</Sticker>
                <Sticker>{themeLabel.toUpperCase()} THEME</Sticker>
                <Sticker>DEFAULT {prettifyFamily(fam).toUpperCase()}</Sticker>
              </div>
              <div className="mt-7 flex flex-wrap gap-3">
                <PrimaryPill href={APP_STORE_URL}>Download on the App Store</PrimaryPill>
                <PrimaryPill href="/gallery/" className="bg-ink hover:bg-black">
                  Browse all {catalog.length}
                </PrimaryPill>
              </div>
            </div>

            <div className="lg:col-span-6">
              <div className="rounded-[28px] border border-border bg-surface p-5 shadow-sm sm:p-7">
                <WidgetSpecCard
                  payload={{
                    id: catItem.id,
                    title: catItem.title,
                    spec: catItem.spec.spec,
                    initialSnapshot: catItem.spec.initialSnapshot,
                  }}
                  family={fam}
                  showSizeSwitcher
                />
                <p className="mt-4 text-center font-mono text-[11px] font-bold tracking-wider text-muted">
                  ↑ LIVE PREVIEW — TAP BUTTONS &amp; SWITCH S / M / L
                </p>
              </div>
            </div>
          </div>
        </MosaicStrip>

        <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
          <div className="grid gap-6 lg:grid-cols-2">
            <div className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                WHAT’S INSIDE THIS WIDGET
              </p>
              <h2 className="mt-2 text-xl font-bold tracking-tight">
                Built as a native custom iPhone widget
              </h2>
              <ul className="mt-4 space-y-2.5 text-sm leading-relaxed text-muted">
                {features.map((feat) => (
                  <li key={feat} className="flex items-start gap-2.5">
                    <span className="mt-0.5 text-success" aria-hidden="true">✓</span>
                    <span>{feat}</span>
                  </li>
                ))}
                <li className="flex items-start gap-2.5">
                  <span className="mt-0.5 text-success" aria-hidden="true">✓</span>
                  <span>Runs on Small (2×2), Medium (4×2), and Large (4×4) Home Screens with {themeLabel} styling</span>
                </li>
              </ul>
            </div>

            <div className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                SAMPLE AI PROMPT
              </p>
              <h2 className="mt-2 text-xl font-bold tracking-tight">
                Customize it in any language
              </h2>
              <blockquote className="mt-4 rounded-2xl border border-border bg-background p-4 text-sm leading-relaxed text-foreground/90">
                “{samplePrompt}”
              </blockquote>
              <p className="mt-3 text-xs leading-relaxed text-muted">
                Paste a prompt like this inside AI Widget Maker, or into{" "}
                <Link href="/plugins/" className="font-semibold text-accent-text hover:underline">
                  ChatGPT, Claude, or Gemini
                </Link>{" "}
                to generate a custom variant you can open on your iPhone in one tap.
              </p>
            </div>
          </div>

          <div className="mt-6 grid gap-6 md:grid-cols-3">
            <div className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                STEP 01
              </p>
              <h2 className="mt-2 text-lg font-bold tracking-tight">Open the Template Gallery</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">
                Install AI Widget Maker on your iPhone and search for “{catItem.title}”
                under {catItem.category}.
              </p>
            </div>
            <div className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                STEP 02
              </p>
              <h2 className="mt-2 text-lg font-bold tracking-tight">Make it yours</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">
                Edit colors, goals, and labels on your iPhone — or tweak it in seconds with
                Widget AI, ChatGPT, Claude, or Gemini.
              </p>
            </div>
            <div className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">
                STEP 03
              </p>
              <h2 className="mt-2 text-lg font-bold tracking-tight">Pin to your Home Screen</h2>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">
                Long-press your Home Screen, add AI Widget Maker in Small, Medium, or Large, and
                select “{catItem.title}”.
              </p>
            </div>
          </div>

          <div className="mt-14">
            <ClosingCTA
              title={`Try ${catItem.title} on your iPhone`}
              sub="iPhone & iPad · Customize in any language · Zero subscriptions."
              secondaryHref="/plugins/"
              secondaryLabel="Use with ChatGPT & Claude →"
            />
          </div>
        </section>

        {related.length > 0 && (
          <section className="border-t border-border bg-surface">
            <div className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6">
              <div className="flex flex-wrap items-end justify-between gap-3">
                <h2 className="text-2xl font-black tracking-tight">More {catItem.category.toLowerCase()} widgets</h2>
                <Link
                  href={catHub ? `/gallery/${catHub.slug}/` : "/gallery/"}
                  className="text-sm font-bold text-accent-text hover:underline"
                >
                  All {catItem.category.toLowerCase()} widgets →
                </Link>
              </div>
              <div className="mt-8 grid gap-5 sm:grid-cols-3">
                {related.map((r) => {
                  const rFam =
                    r.spec.showcaseFamily === "small" || r.spec.showcaseFamily === "large"
                      ? r.spec.showcaseFamily
                      : "medium";
                  return (
                    <article
                      key={r.id}
                      className="flex flex-col overflow-hidden rounded-[24px] border border-border bg-background shadow-sm"
                    >
                      <div className="wallpaper flex min-h-[190px] items-center justify-center border-b border-border p-4">
                        <WidgetSpecCard
                          payload={{
                            id: r.id,
                            title: r.title,
                            spec: r.spec.spec,
                            initialSnapshot: r.spec.initialSnapshot,
                          }}
                          family={rFam}
                          maxHeight={170}
                          maxSmallScale={1.04}
                        />
                      </div>
                      <div className="p-4">
                        <Link
                          href={`/gallery/${r.id}/`}
                          className="font-bold tracking-tight hover:text-accent-text"
                        >
                          {r.title} →
                        </Link>
                        <p className="mt-1 line-clamp-2 text-sm text-muted">{r.description}</p>
                      </div>
                    </article>
                  );
                })}
              </div>
            </div>
          </section>
        )}
      </main>
    );
  }

  // 3. Fallback: legacy 8 showcase slug pages so existing URLs never 404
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
              <Sticker>SIZES S / M / L</Sticker>
              <Sticker tone="blue">{KIND_LABEL[template.kind].toUpperCase()}</Sticker>
            </div>
            <div className="mt-7 flex flex-wrap gap-3">
              <PrimaryPill href="/download/">Use Template — Free</PrimaryPill>
              <PrimaryPill href="/plugins/" className="bg-ink hover:bg-black">
                Customize with AI
              </PrimaryPill>
            </div>
          </div>
          <div className="lg:col-span-6">
            <div className="mx-auto max-w-md">
              <TemplateWidget kind={template.kind} />
            </div>
            <p className="mt-3 text-center font-mono text-[11px] font-bold tracking-wider text-muted">
              ↑ LIVE PREVIEW — GO ON, TAP IT
            </p>
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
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
            </article>

            <article id="surfaces">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">03</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">Sizes &amp; surfaces</h2>
              <p className="mt-3 max-w-xl text-[15px] leading-relaxed text-muted">
                Pin it Small (2×2), Medium (4×2), or Large (4×4) — plus Lock Screen
                accessories where the layout fits.
              </p>
              <Link href="/widgets/" className="mt-3 inline-block text-sm font-bold text-accent-text hover:underline">
                See true-scale sizes →
              </Link>
            </article>

            <article id="customize">
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">04</p>
              <h2 className="mt-3 text-2xl font-bold tracking-tight">Make it yours</h2>
              <ol className="mt-4 max-w-xl list-decimal space-y-2 pl-5 text-[15px] leading-relaxed text-muted">
                <li>Open AI Widget Maker and customize colors, labels, or goals in seconds.</li>
                <li>Ask for changes in any language: larger text, a different goal, or a new palette.</li>
                <li>Pin the result from the widget picker — your original template stays untouched.</li>
              </ol>
            </article>
          </div>
        </div>
      </section>

      <section className="border-t border-border bg-surface">
        <div className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6">
          <div className="flex flex-wrap items-end justify-between gap-3">
            <h2 className="text-2xl font-black tracking-tight">Related templates</h2>
            <Link href="/gallery/" className="text-sm font-bold text-accent-text hover:underline">
              All {catalog.length} templates →
            </Link>
          </div>
          <div className="mt-8 grid gap-6 sm:grid-cols-3">
            {related.map((t) => (
              <Link key={t.slug} href={`/gallery/${t.slug}/`} className="group block">
                <div className="transition-transform duration-200 group-hover:scale-[1.02]">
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
