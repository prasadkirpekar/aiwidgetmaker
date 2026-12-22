import type { MetadataRoute } from "next";
import { TEMPLATES } from "@/data/content";
import { GUIDES } from "@/data/guides";
import metaData from "@/data/templatesMeta.json";
import { CATEGORY_HUBS, type CatalogTemplateMeta } from "@/data/catalog";

export const dynamic = "force-static";

const BASE = "https://aiwidgetmaker.app";
const LAST_MOD = new Date("2026-12-22T00:00:00Z");

const CORE_ROUTES: Array<{ path: string; changeFrequency: "weekly" | "monthly"; priority: number }> = [
  { path: "/", changeFrequency: "weekly", priority: 1.0 },
  { path: "/features/", changeFrequency: "monthly", priority: 0.9 },
  { path: "/studio/", changeFrequency: "monthly", priority: 0.9 },
  { path: "/plugins/", changeFrequency: "monthly", priority: 0.9 },
  { path: "/gallery/", changeFrequency: "weekly", priority: 0.95 },
  { path: "/guides/", changeFrequency: "weekly", priority: 0.9 },
  { path: "/pricing/", changeFrequency: "monthly", priority: 0.9 },
  { path: "/download/", changeFrequency: "monthly", priority: 0.9 },
  { path: "/byok/", changeFrequency: "monthly", priority: 0.8 },
  { path: "/data-sources/", changeFrequency: "monthly", priority: 0.8 },
  { path: "/widgets/", changeFrequency: "monthly", priority: 0.8 },
  { path: "/support/", changeFrequency: "monthly", priority: 0.7 },
  { path: "/support/faq/", changeFrequency: "monthly", priority: 0.7 },
  { path: "/contact/", changeFrequency: "monthly", priority: 0.6 },
  { path: "/changelog/", changeFrequency: "monthly", priority: 0.6 },
  { path: "/privacy/", changeFrequency: "monthly", priority: 0.6 },
  { path: "/terms/", changeFrequency: "monthly", priority: 0.5 },
];

export default function sitemap(): MetadataRoute.Sitemap {
  const catalogMeta = metaData as unknown as CatalogTemplateMeta[];
  const seen = new Set<string>();
  const entries: MetadataRoute.Sitemap = CORE_ROUTES.map((r) => ({
    url: `${BASE}${r.path}`,
    lastModified: LAST_MOD,
    changeFrequency: r.changeFrequency,
    priority: r.priority,
  }));

  for (const hub of CATEGORY_HUBS) {
    seen.add(hub.slug);
    entries.push({
      url: `${BASE}/gallery/${hub.slug}/`,
      lastModified: LAST_MOD,
      changeFrequency: "weekly",
      priority: 0.85,
    });
  }

  for (const g of GUIDES) {
    entries.push({
      url: `${BASE}/guides/${g.slug}/`,
      lastModified: LAST_MOD,
      changeFrequency: "monthly",
      priority: 0.85,
    });
  }

  for (const t of catalogMeta) {
    if (!seen.has(t.id)) {
      seen.add(t.id);
      entries.push({
        url: `${BASE}/gallery/${t.id}/`,
        lastModified: LAST_MOD,
        changeFrequency: "monthly",
        priority: 0.7,
      });
    }
  }
  for (const t of TEMPLATES) {
    if (!seen.has(t.slug)) {
      entries.push({
        url: `${BASE}/gallery/${t.slug}/`,
        lastModified: LAST_MOD,
        changeFrequency: "monthly",
        priority: 0.6,
      });
    }
  }
  return entries;
}
