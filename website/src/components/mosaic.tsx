import Link from "next/link";
import type { ReactNode } from "react";

/* Shared v2 Mosaic primitives: pill CTAs, sticker chips, ghost-number
   chapter headings, breadcrumb pills and the slim mosaic page hero. */

export function PrimaryPill({
  href,
  children,
  className = "",
}: {
  href: string;
  children: ReactNode;
  className?: string;
}) {
  const hasCustomBg = /\bbg-/.test(className);
  const hasCustomText = /\btext-(?!xs|sm|base|lg|xl|2xl|left|center|right)/.test(className);
  const defaults = `${hasCustomBg ? "" : "bg-accent hover:bg-accent-hover"} ${hasCustomText ? "" : "text-white"}`;
  const cls = `inline-flex min-h-[52px] items-center justify-center gap-2 rounded-full px-7 text-base font-semibold shadow-md transition ${defaults} ${className}`;
  if (href.startsWith("https://") || href.startsWith("http://")) {
    return (
      <a href={href} target="_blank" rel="noopener noreferrer" className={cls}>
        {children}
      </a>
    );
  }
  return (
    <Link href={href} className={cls}>
      {children}
    </Link>
  );
}

export function GhostPill({
  href,
  children,
  className = "",
}: {
  href: string;
  children: ReactNode;
  className?: string;
}) {
  return (
    <Link
      href={href}
      className={`inline-flex min-h-[52px] items-center justify-center gap-2 rounded-full border border-border bg-surface px-7 text-base font-semibold text-foreground shadow-sm transition hover:bg-surface-2 ${className}`}
    >
      {children}
    </Link>
  );
}

export function Sticker({ children, tone = "surface" }: { children: ReactNode; tone?: "surface" | "blue" | "lime" | "ink" }) {
  const tones: Record<string, string> = {
    surface: "border-border bg-surface text-muted",
    blue: "border-transparent bg-accent-soft text-accent-text",
    lime: "border-transparent bg-brandlime text-limeink",
    ink: "border-transparent bg-ink text-white",
  };
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 font-mono text-[11px] font-semibold tracking-wider ${tones[tone]}`}
    >
      {children}
    </span>
  );
}

export function Breadcrumb({ items }: { items: { label: string; href?: string }[] }) {
  return (
    <nav aria-label="Breadcrumb" className="flex flex-wrap items-center gap-1.5">
      {items.map((item, i) => (
        <span key={item.label} className="flex items-center gap-1.5">
          {i > 0 && <span className="text-muted" aria-hidden="true">/</span>}
          {item.href ? (
            <Link
              href={item.href}
              className="rounded-full border border-border bg-surface px-3 py-1 font-mono text-[11px] font-semibold tracking-wider text-muted transition hover:text-foreground"
            >
              {item.label}
            </Link>
          ) : (
            <span className="rounded-full bg-ink px-3 py-1 font-mono text-[11px] font-semibold tracking-wider text-white">
              {item.label}
            </span>
          )}
        </span>
      ))}
    </nav>
  );
}

export function ChapterLabel({ index, title }: { index: string; title: string }) {
  return (
    <div className="flex items-end gap-3">
      <span className="ghost-num text-6xl font-black leading-none sm:text-7xl" aria-hidden="true">
        {index}
      </span>
      <div className="pb-1">
        <p className="font-mono text-[11px] font-bold tracking-[0.18em] text-accent-text">
          CHAPTER {index}
        </p>
        <h2 className="mt-1 text-2xl font-bold tracking-tight text-foreground sm:text-3xl">
          {title}
        </h2>
      </div>
    </div>
  );
}

/** Slim wallpaper strip used at the top of every subpage. */
export function MosaicStrip({ children }: { children: ReactNode }) {
  return (
    <div className="wallpaper relative overflow-hidden border-b border-border">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-0 opacity-[0.35]"
        style={{
          backgroundImage: "radial-gradient(var(--surface-3) 1.5px, transparent 1.5px)",
          backgroundSize: "26px 26px",
        }}
      />
      <div className="relative mx-auto w-full max-w-6xl px-4 pb-10 pt-28 sm:px-6 sm:pt-32">
        {children}
      </div>
    </div>
  );
}

export function PageTitle({
  title,
  highlight,
  sub,
}: {
  title: ReactNode;
  highlight?: string;
  sub?: string;
}) {
  return (
    <>
      <h1 className="max-w-3xl text-[44px] font-black leading-[1.12] tracking-[-0.03em] text-foreground sm:text-6xl lg:text-7xl">
        {title}{" "}
        {highlight && (
          <span className="inline-block whitespace-nowrap rounded-[14px] bg-cobalt px-3 py-0.5 text-white">
            {highlight}
          </span>
        )}
      </h1>
      {sub && <p className="mt-5 max-w-xl text-base leading-relaxed text-muted sm:text-lg">{sub}</p>}
    </>
  );
}

/** Unified closing call-to-action band used consistently across pages. */
export function ClosingCTA({
  title = "Ready to build your widget?",
  sub = "Free to download · iPhone & iPad · Zero subscriptions.",
  primaryHref = "https://apps.apple.com/app/ai-widget-maker/id6847517404",
  primaryLabel = "Download on the App Store",
  secondaryHref,
  secondaryLabel,
}: {
  title?: string;
  sub?: string;
  primaryHref?: string;
  primaryLabel?: string;
  secondaryHref?: string;
  secondaryLabel?: string;
}) {
  return (
    <div className="flex flex-wrap items-center justify-between gap-6 rounded-[28px] bg-brandlime p-8 text-limeink sm:p-10">
      <div>
        <h2 className="text-2xl font-black tracking-[-0.02em] sm:text-3xl">{title}</h2>
        <p className="mt-1 text-sm text-limeink/80 sm:text-[15px]">{sub}</p>
      </div>
      <div className="flex flex-wrap gap-3">
        <PrimaryPill href={primaryHref} className="bg-ink hover:bg-black">
          {primaryLabel}
        </PrimaryPill>
        {secondaryHref && secondaryLabel && (
          <PrimaryPill href={secondaryHref} className="bg-white text-limeink hover:bg-white/90">
            {secondaryLabel}
          </PrimaryPill>
        )}
      </div>
    </div>
  );
}
