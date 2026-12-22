"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { WidgetSpecCard } from "./WidgetSpecCard";
import {
  CATALOG_CATEGORIES,
  prettifyFamily,
  type CatalogTemplate,
  type CatalogTemplateMeta,
} from "@/data/catalog";

const PAGE_SIZE = 18;

export function CatalogGallery({
  initialTemplates,
  meta,
}: {
  initialTemplates: CatalogTemplate[];
  meta: CatalogTemplateMeta[];
}) {
  const router = useRouter();
  const [query, setQuery] = useState("");
  const [cat, setCat] = useState<(typeof CATALOG_CATEGORIES)[number]>("All");
  const [visibleCount, setVisibleCount] = useState(PAGE_SIZE);
  const [fullMap, setFullMap] = useState<Map<string, CatalogTemplate>>(() => {
    const m = new Map<string, CatalogTemplate>();
    initialTemplates.forEach((t) => m.set(t.id, t));
    return m;
  });
  const [loadingAll, setLoadingAll] = useState(true);

  useEffect(() => {
    let cancelled = false;
    fetch("/data/templates.json")
      .then((res) => (res.ok ? res.json() : null))
      .then((rows: CatalogTemplate[] | null) => {
        if (cancelled || !Array.isArray(rows)) return;
        const next = new Map<string, CatalogTemplate>();
        rows.forEach((t) => next.set(t.id, t));
        setFullMap(next);
      })
      .catch(() => {})
      .finally(() => {
        if (!cancelled) setLoadingAll(false);
      });
    return () => {
      cancelled = true;
    };
  }, []);

  const counts = useMemo(() => {
    const c: Record<string, number> = { All: meta.length };
    meta.forEach((t) => {
      c[t.category] = (c[t.category] || 0) + 1;
    });
    return c;
  }, [meta]);

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    return meta.filter((t) => {
      const inCat = cat === "All" || t.category === cat;
      if (!inCat) return false;
      if (!q) return true;
      return `${t.title} ${t.description} ${t.category} ${t.surfaceTheme} ${t.showcaseFamily}`
        .toLowerCase()
        .includes(q);
    });
  }, [meta, cat, query]);

  const shown = filtered.slice(0, visibleCount);
  const remaining = Math.max(0, filtered.length - shown.length);

  function selectCategory(nextCat: (typeof CATALOG_CATEGORIES)[number]) {
    setCat(nextCat);
    setVisibleCount(PAGE_SIZE);
  }

  return (
    <div>
      {/* Search + category filter */}
      <div className="space-y-4">
        <div className="flex flex-wrap items-center gap-3">
          <div className="relative min-w-[240px] flex-1">
            <label className="sr-only" htmlFor="catalog-search">
              Search {meta.length} widget templates
            </label>
            <span
              aria-hidden="true"
              className="pointer-events-none absolute left-5 top-1/2 -translate-y-1/2 text-muted"
            >
              ⌕
            </span>
            <input
              id="catalog-search"
              type="search"
              value={query}
              onChange={(e) => {
                setQuery(e.target.value);
                setVisibleCount(PAGE_SIZE);
              }}
              placeholder={`Search all ${meta.length} templates (e.g. water, pomodoro, coffee, budget)…`}
              className="min-h-[52px] w-full rounded-full border border-border bg-surface py-3 pl-11 pr-5 text-[15px] shadow-sm outline-none transition focus:border-accent"
            />
          </div>
          {(query || cat !== "All") && (
            <button
              type="button"
              onClick={() => {
                setQuery("");
                setCat("All");
                setVisibleCount(PAGE_SIZE);
              }}
              className="min-h-[52px] rounded-full border border-border bg-surface px-5 text-sm font-semibold text-muted transition hover:text-foreground"
            >
              Reset
            </button>
          )}
        </div>

        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap gap-2" role="group" aria-label="Template category">
            {CATALOG_CATEGORIES.map((c) => (
              <button
                key={c}
                type="button"
                onClick={() => selectCategory(c)}
                aria-pressed={cat === c}
                className={`min-h-10 rounded-full px-4 text-sm font-semibold transition ${
                  cat === c
                    ? "bg-accent text-white shadow-sm"
                    : "border border-border bg-surface text-muted hover:text-foreground"
                }`}
              >
                {c}{" "}
                <span className={`ml-0.5 text-xs ${cat === c ? "text-white/80" : "text-muted/80"}`}>
                  {counts[c] ?? 0}
                </span>
              </button>
            ))}
          </div>
          <p className="font-mono text-[11px] font-bold uppercase tracking-wider text-muted">
            Showing {shown.length} of {filtered.length}
            {loadingAll && shown.some((item) => !fullMap.has(item.id)) ? " · loading…" : ""}
          </p>
        </div>
      </div>

      {/* Results grid */}
      {filtered.length === 0 ? (
        <div className="mt-10 rounded-[28px] border border-dashed border-border bg-surface p-12 text-center">
          <p className="text-lg font-bold text-foreground">No templates match “{query}”</p>
          <p className="mt-1.5 text-sm text-muted">
            Try a simpler keyword like “habit”, “timer”, “steps”, “quote”, or “budget”.
          </p>
        </div>
      ) : (
        <div className="mt-8 grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
          {shown.map((item) => {
            const full = fullMap.get(item.id);
            const fam = item.showcaseFamily;
            return (
              <article
                key={item.id}
                onClick={(ev) => {
                  const target = ev.target as HTMLElement | null;
                  if (target?.closest("button, a, input, select, textarea, [role='button']")) return;
                  router.push(`/gallery/${item.id}/`);
                }}
                className="group flex cursor-pointer flex-col overflow-hidden rounded-[26px] border border-border bg-surface shadow-sm transition hover:border-accent/40 hover:shadow-md"
              >
                <div className="wallpaper flex min-h-[206px] items-center justify-center border-b border-border p-4">
                  {full ? (
                    <WidgetSpecCard
                      payload={{
                        id: full.id,
                        title: full.title,
                        spec: full.spec.spec,
                        initialSnapshot: full.spec.initialSnapshot,
                      }}
                      family={fam === "large" ? "large" : fam === "small" ? "small" : "medium"}
                      maxHeight={fam === "large" ? 210 : 176}
                      maxSmallScale={1.08}
                    />
                  ) : (
                    <div
                      className="flex h-[150px] w-full animate-pulse items-center justify-center rounded-[20px] bg-surface/60 text-xs font-semibold text-muted"
                      aria-hidden="true"
                    >
                      Loading preview…
                    </div>
                  )}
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
      )}

      {/* Show more pagination */}
      {remaining > 0 && (
        <div className="mt-10 flex flex-col items-center gap-3">
          <button
            type="button"
            onClick={() => setVisibleCount((n) => n + PAGE_SIZE)}
            className="inline-flex min-h-[52px] items-center justify-center gap-2 rounded-full bg-ink px-8 text-base font-semibold text-white shadow-md transition hover:bg-black"
          >
            Show {Math.min(PAGE_SIZE, remaining)} more templates ({remaining} left)
          </button>
          <p className="font-mono text-[11px] font-bold uppercase tracking-wider text-muted">
            Tap any button inside a preview to test it live
          </p>
        </div>
      )}
    </div>
  );
}
