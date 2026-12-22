"use client";

import { useState } from "react";
import Link from "next/link";
import { WidgetSpecCard } from "./WidgetSpecCard";
import type { CatalogTemplate } from "@/data/catalog";

export function CopyTextButton({
  text,
  label = "Copy",
  copiedLabel = "✓ Copied!",
  className = "",
}: {
  text: string;
  label?: string;
  copiedLabel?: string;
  className?: string;
}) {
  const [copied, setCopied] = useState(false);

  async function onCopy() {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      window.prompt("Copy:", text);
    }
    setCopied(true);
    window.setTimeout(() => setCopied(false), 1800);
  }

  return (
    <button
      type="button"
      onClick={onCopy}
      className={`inline-flex min-h-10 shrink-0 items-center justify-center rounded-full bg-accent px-4 text-xs font-bold text-white transition hover:bg-accent-hover ${className}`}
    >
      {copied ? copiedLabel : label}
    </button>
  );
}

export function GuideWidgetPreview({
  template,
  caption,
  showSizeSwitcher = false,
}: {
  template: CatalogTemplate;
  caption?: string;
  showSizeSwitcher?: boolean;
}) {
  const fam =
    template.spec.showcaseFamily === "small" || template.spec.showcaseFamily === "large"
      ? template.spec.showcaseFamily
      : "medium";
  return (
    <figure className="my-6 rounded-[26px] border border-border bg-surface p-5 shadow-sm">
      <div className="wallpaper rounded-[20px] border border-border p-4 sm:p-5">
        <WidgetSpecCard
          payload={{
            id: template.id,
            title: template.title,
            spec: template.spec.spec,
            initialSnapshot: template.spec.initialSnapshot,
          }}
          family={fam}
          maxHeight={showSizeSwitcher ? 300 : fam === "large" ? 230 : 185}
          showSizeSwitcher={showSizeSwitcher}
        />
      </div>
      <figcaption className="mt-3 flex flex-wrap items-center justify-between gap-2 text-xs text-muted">
        <span>{caption || `${template.title} — tap buttons inside to try it live`}</span>
        <Link
          href={`/gallery/${template.id}/`}
          className="font-semibold text-accent-text hover:underline"
        >
          Open {template.title} →
        </Link>
      </figcaption>
    </figure>
  );
}

export function GuideShowcaseGrid({
  items,
}: {
  items: { template: CatalogTemplate; badge?: string; bestFor: string }[];
}) {
  return (
    <div className="mt-6 grid gap-5 sm:grid-cols-2">
      {items.map(({ template, badge, bestFor }) => {
        const fam =
          template.spec.showcaseFamily === "small" || template.spec.showcaseFamily === "large"
            ? template.spec.showcaseFamily
            : "medium";
        return (
          <article
            key={template.id}
            className="flex flex-col overflow-hidden rounded-[24px] border border-border bg-surface shadow-sm transition hover:border-accent/40 hover:shadow-md"
          >
            <div className="wallpaper flex min-h-[196px] items-center justify-center border-b border-border p-4">
              <WidgetSpecCard
                payload={{
                  id: template.id,
                  title: template.title,
                  spec: template.spec.spec,
                  initialSnapshot: template.spec.initialSnapshot,
                }}
                family={fam}
                maxHeight={fam === "large" ? 196 : 168}
                maxSmallScale={1.08}
              />
            </div>
            <div className="flex flex-1 flex-col p-5">
              <div className="flex items-center justify-between gap-2">
                <span className="rounded-full bg-accent-soft px-2.5 py-0.5 font-mono text-[10px] font-bold uppercase tracking-wider text-accent-text">
                  {badge || template.category}
                </span>
                <span className="font-mono text-[10px] font-semibold uppercase text-muted">
                  {fam}
                </span>
              </div>
              <h3 className="mt-2.5 text-lg font-bold tracking-tight text-foreground">
                <Link href={`/gallery/${template.id}/`} className="hover:text-accent-text">
                  {template.title}
                </Link>
              </h3>
              <p className="mt-1 text-sm leading-relaxed text-muted">{bestFor}</p>
              <Link
                href={`/gallery/${template.id}/`}
                className="mt-auto pt-3 text-xs font-bold text-accent-text hover:underline"
              >
                Preview sizes →
              </Link>
            </div>
          </article>
        );
      })}
    </div>
  );
}

export function GuidePromptGrid({
  items,
}: {
  items: { template: CatalogTemplate; tag: string; title: string; prompt: string; tip?: string }[];
}) {
  return (
    <div className="mt-6 grid gap-5 sm:grid-cols-2">
      {items.map((item) => {
        const fam =
          item.template.spec.showcaseFamily === "small" || item.template.spec.showcaseFamily === "large"
            ? item.template.spec.showcaseFamily
            : "medium";
        return (
          <article
            key={item.template.id + item.title}
            className="flex flex-col overflow-hidden rounded-[24px] border border-border bg-surface shadow-sm"
          >
            <div className="wallpaper flex min-h-[192px] items-center justify-center border-b border-border p-4">
              <WidgetSpecCard
                payload={{
                  id: item.template.id,
                  title: item.template.title,
                  spec: item.template.spec.spec,
                  initialSnapshot: item.template.spec.initialSnapshot,
                }}
                family={fam}
                maxHeight={fam === "large" ? 192 : 165}
                maxSmallScale={1.06}
              />
            </div>
            <div className="flex flex-1 flex-col p-5">
              <div className="flex items-center justify-between gap-2">
                <span className="rounded-full bg-brandlime px-2.5 py-0.5 font-mono text-[10px] font-bold uppercase tracking-wider text-limeink">
                  {item.tag}
                </span>
                <Link
                  href={`/gallery/${item.template.id}/`}
                  className="text-xs font-semibold text-muted hover:text-accent-text"
                >
                  Template →
                </Link>
              </div>
              <h3 className="mt-2.5 text-base font-bold tracking-tight text-foreground">
                {item.title}
              </h3>
              <blockquote className="mt-2.5 rounded-2xl border border-border bg-background p-3.5 text-xs leading-relaxed text-foreground/90">
                “{item.prompt}”
              </blockquote>
              {item.tip && (
                <p className="mt-2 text-xs leading-relaxed text-muted">
                  <strong className="text-foreground">Tip:</strong> {item.tip}
                </p>
              )}
              <div className="mt-auto pt-4">
                <CopyTextButton text={item.prompt} label="Copy prompt" className="w-full" />
              </div>
            </div>
          </article>
        );
      })}
    </div>
  );
}
