import type { Metadata } from "next";
import Link from "next/link";
import { Breadcrumb, ClosingCTA, MosaicStrip, PageTitle, Sticker } from "@/components/mosaic";
import { CatalogGallery } from "@/components/CatalogGallery";
import { JsonLd } from "@/components/JsonLd";
import { pageMeta } from "@/lib/seo";
import featuredData from "@/data/templatesFeatured.json";
import metaData from "@/data/templatesMeta.json";
import { CATEGORY_HUBS, type CatalogTemplate, type CatalogTemplateMeta } from "@/data/catalog";

const initialTemplates = featuredData as unknown as CatalogTemplate[];
const allMeta = metaData as unknown as CatalogTemplateMeta[];

export const metadata: Metadata = pageMeta({
  title: `${allMeta.length} Custom iPhone Widget Templates`,
  description: `Browse ${allMeta.length} live custom widget templates for iPhone across Habits, Aesthetic, Productivity, Countdowns, Finance, and Fun & Social.`,
  path: "/gallery/",
});

const GALLERY_SCHEMA = {
  "@context": "https://schema.org",
  "@type": "CollectionPage",
  name: "Custom iPhone Widget Templates",
  url: "https://aiwidgetmaker.app/gallery/",
  description: `Browse ${allMeta.length} interactive custom widget templates for iPhone Home Screen and Lock Screen.`,
  isPartOf: { "@type": "WebSite", name: "AI Widget Maker", url: "https://aiwidgetmaker.app/" },
};

export default function GalleryPage() {
  return (
    <main className="flex-1">
      <JsonLd data={GALLERY_SCHEMA} />
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "GALLERY" }]} />
        <div className="mt-8 max-w-3xl">
          <PageTitle
            title={`${allMeta.length} custom widgets,`}
            highlight="live & ready."
            sub="Every template below runs on our real widget engine — tap buttons, check off items, search by keyword, or open any design to try Small, Medium, and Large sizes."
          />
          <div className="mt-5 flex flex-wrap gap-2">
            <Sticker tone="lime">{allMeta.length} LIVE PREVIEWS</Sticker>
            <Sticker>ZERO SUBSCRIPTIONS</Sticker>
          </div>
          <nav aria-label="Widget categories" className="mt-6 flex flex-wrap gap-2">
            {CATEGORY_HUBS.map((hub) => (
              <Link
                key={hub.slug}
                href={`/gallery/${hub.slug}/`}
                className="rounded-full border border-border bg-surface px-3.5 py-1.5 text-xs font-semibold text-muted transition hover:border-accent/50 hover:text-foreground"
              >
                {hub.category} widgets →
              </Link>
            ))}
          </nav>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6 sm:py-16">
        <CatalogGallery initialTemplates={initialTemplates} meta={allMeta} />
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-20 sm:px-6">
        <ClosingCTA
          title="Describe your own — in any language"
          sub="English, 日本語, Español, Français, 한국어, and more — build custom widgets inside the iOS app or with ChatGPT, Claude & Gemini."
          secondaryHref="/plugins/"
          secondaryLabel="Use with ChatGPT & Claude →"
        />
      </section>
    </main>
  );
}
