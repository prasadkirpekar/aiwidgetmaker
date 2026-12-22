import type { Metadata } from "next";
import { Breadcrumb, ClosingCTA, MosaicStrip, PageTitle } from "@/components/mosaic";
import { JsonLd } from "@/components/JsonLd";
import { GuidesFilter, type GuideCardItem } from "@/components/GuidesFilter";
import { GUIDE_FORMAT_LABEL, GUIDES } from "@/data/guides";
import { pageMeta, SITE_URL } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Guides for Custom iPhone Widgets",
  description:
    "How-to guides, honest comparisons, live widget showcases, copy-paste AI prompt recipes, and WidgetKit playbooks for iPhone.",
  path: "/guides/",
});

const GUIDES_SCHEMA = [
  {
    "@context": "https://schema.org",
    "@type": "CollectionPage",
    name: "Guides for Custom iPhone Widgets",
    url: `${SITE_URL}/guides/`,
    description:
      "How-to guides, honest comparisons, live widget showcases, copy-paste AI prompt recipes, and WidgetKit playbooks for iPhone.",
    isPartOf: { "@type": "WebSite", name: "AI Widget Maker", url: `${SITE_URL}/` },
  },
  {
    "@context": "https://schema.org",
    "@type": "BreadcrumbList",
    itemListElement: [
      { "@type": "ListItem", position: 1, name: "Home", item: `${SITE_URL}/` },
      { "@type": "ListItem", position: 2, name: "Guides", item: `${SITE_URL}/guides/` },
    ],
  },
];

export default function GuidesIndexPage() {
  const items: GuideCardItem[] = GUIDES.map((g) => ({
    slug: g.slug,
    format: g.format,
    formatLabel: GUIDE_FORMAT_LABEL[g.format],
    kicker: g.kicker,
    readTime: g.readTime,
    shortTitle: g.shortTitle,
    description: g.description,
    updated: g.updated,
  }));

  return (
    <main className="flex-1">
      <JsonLd data={GUIDES_SCHEMA} />
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "GUIDES" }]} />
        <div className="mt-8 max-w-3xl">
          <PageTitle
            title="Custom widget"
            highlight="guides."
            sub="Five practical formats — how-to tutorials, honest comparisons, live showcases, copy-paste prompt recipes, and troubleshooting playbooks."
          />
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-14 sm:px-6 sm:py-16">
        <GuidesFilter guides={items} />

        <div className="mt-14">
          <ClosingCTA
            title="Ready to build your first custom widget?"
            sub="iPhone & iPad · 142 live templates · Zero subscriptions."
            secondaryHref="/gallery/"
            secondaryLabel="Browse 142 templates →"
          />
        </div>
      </section>
    </main>
  );
}
