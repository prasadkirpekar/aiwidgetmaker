"use client";

import { useState } from "react";
import Link from "next/link";
import { Sticker } from "./mosaic";
import type { GuideFormat } from "@/data/guides";

export interface GuideCardItem {
  slug: string;
  format: GuideFormat;
  formatLabel: string;
  kicker: string;
  readTime: string;
  shortTitle: string;
  description: string;
  updated: string;
}

const FORMAT_FILTERS: { key: "all" | GuideFormat; label: string }[] = [
  { key: "all", label: "All guides" },
  { key: "how-to", label: "How-To" },
  { key: "comparison", label: "Comparison" },
  { key: "showcase", label: "Showcase" },
  { key: "cookbook", label: "Prompt Cookbook" },
  { key: "playbook", label: "Playbook" },
];

const FORMAT_TONE: Record<GuideFormat, "blue" | "lime" | "ink" | "surface"> = {
  "how-to": "blue",
  comparison: "ink",
  showcase: "lime",
  cookbook: "lime",
  playbook: "surface",
};

export function GuidesFilter({ guides }: { guides: GuideCardItem[] }) {
  const [active, setActive] = useState<"all" | GuideFormat>("all");
  const visible = active === "all" ? guides : guides.filter((g) => g.format === active);

  return (
    <div>
      <div className="mb-8 flex flex-wrap gap-2" role="tablist" aria-label="Filter guides by format">
        {FORMAT_FILTERS.map((f) => {
          const count = f.key === "all" ? guides.length : guides.filter((g) => g.format === f.key).length;
          return (
            <button
              key={f.key}
              type="button"
              role="tab"
              aria-selected={active === f.key}
              onClick={() => setActive(f.key)}
              className={`min-h-10 rounded-full px-4 text-sm font-semibold transition ${
                active === f.key
                  ? "bg-accent text-white shadow-sm"
                  : "border border-border bg-surface text-muted hover:border-accent/40 hover:text-foreground"
              }`}
            >
              {f.label} <span className={active === f.key ? "text-white/80" : "text-muted/80"}>({count})</span>
            </button>
          );
        })}
      </div>

      <div className="grid gap-6 md:grid-cols-2">
        {visible.map((g) => (
          <Link
            key={g.slug}
            href={`/guides/${g.slug}/`}
            className="group flex flex-col rounded-[28px] border border-border bg-surface p-7 shadow-sm transition hover:border-accent/40 hover:shadow-md"
          >
            <div className="flex items-center justify-between gap-2">
              <Sticker tone={FORMAT_TONE[g.format]}>{g.formatLabel.toUpperCase()}</Sticker>
              <span className="font-mono text-[11px] font-semibold text-muted">{g.readTime}</span>
            </div>
            <h2 className="mt-4 text-2xl font-black tracking-tight text-foreground transition group-hover:text-accent-text">
              {g.shortTitle}
            </h2>
            <p className="mt-2 text-sm leading-relaxed text-muted">{g.description}</p>
            <span className="mt-auto pt-5 text-sm font-bold text-accent-text">
              Read {g.formatLabel.toLowerCase()} →
            </span>
          </Link>
        ))}
      </div>
    </div>
  );
}
