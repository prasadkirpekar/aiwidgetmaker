import type { Metadata } from "next";
import Link from "next/link";
import {
  CountdownWidget,
  LockAccessories,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill } from "@/components/mosaic";
import { SurfaceSwitcher } from "@/components/interactive";

export const metadata: Metadata = {
  title: "Widget Sizes & Home Screen Guide",
  description:
    "Small 2×2, Medium 4×2, Large 4×4, Lock Screen accessories and StandBy — plus the honest 3-step guide to adding a widget on iPhone.",
};

const STEPS = [
  {
    n: "1",
    title: "Long-press your Home Screen",
    body: "Press and hold any empty area until apps jiggle, then tap Edit (or +) in the top-left corner.",
  },
  {
    n: "2",
    title: "Search “AI Widget Maker”",
    body: "Choose Small (2×2), Medium (4×2), or Large (4×4) and tap Add Widget. Extra Large is iPad-only, so iPhone won't offer it.",
  },
  {
    n: "3",
    title: "Pick your design",
    body: "Long-press the new widget and tap Edit Widget to choose which design it displays. Tap +1 right from the Home Screen — no app launch needed.",
  },
];

export default function WidgetsPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "FEATURES", href: "/features/" },
            { label: "SIZES & GUIDE" },
          ]}
        />
        <div className="mt-8">
          <PageTitle
            title="Every corner"
            highlight="of your phone."
            sub="True-scale sizes, Lock Screen accessories, and StandBy — plus the honest way widgets actually get onto a Home Screen."
          />
        </div>
      </MosaicStrip>

      {/* True-scale mosaic on wallpaper */}
      <section className="wallpaper border-b border-border">
        <div className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20">
          <div className="grid items-start gap-6 md:grid-cols-12">
            <figure className="md:col-span-4">
              <div className="-rotate-2">
                <WaterWidget />
              </div>
              <figcaption className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                SMALL 2×2 · ADAPTIVE
              </figcaption>
            </figure>
            <figure className="md:col-span-5 md:pt-10">
              <div className="rotate-1">
                <CountdownWidget interactive={false} />
              </div>
              <figcaption className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                MEDIUM 4×2 · BERRY — CHECKLIST + DOT MATRIX
              </figcaption>
            </figure>
            <figure className="md:col-span-3 md:pt-24">
              <div className="rotate-2">
                <PickleballWidget />
              </div>
              <figcaption className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                SMALL 2×2 · LIME
              </figcaption>
            </figure>
          </div>

          <figure className="mx-auto mt-12 max-w-2xl">
            <div className="-rotate-1">
              <MeetingWidget />
            </div>
            <figcaption className="mt-3 text-center font-mono text-[11px] font-bold tracking-wider text-muted">
              LARGE 4×4 · COBALT — BULLETS + JOIN ACTION
            </figcaption>
          </figure>
        </div>
      </section>

      {/* Lock Screen + StandBy */}
      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6">
        <ChapterLabel index="01" title="Lock Screen & StandBy" />
        <div className="mt-10 grid gap-6 lg:grid-cols-2">
          <div className="rounded-[28px] bg-gradient-to-br from-[#2a3140] to-[#11151f] p-8">
            <LockAccessories className="mx-auto max-w-md" />
            <p className="mt-5 text-center text-sm text-white/70">
              Circular, rectangular, and inline accessories — glanceable without unlocking.
            </p>
            <p className="mt-1 text-center font-mono text-[11px] font-bold tracking-wider text-white/50">
              LOCK SCREEN ACCESSORIES
            </p>
          </div>
          <div className="flex items-center gap-6 rounded-[28px] bg-[#0b0d12] p-8 text-white">
            <div className="min-w-0 flex-1">
              <p className="text-3xl font-black tabular-nums">9:41</p>
              <p className="mt-1 text-sm text-white/70">StandBy nightstand mode</p>
              <p className="mt-3 font-mono text-[11px] font-bold tracking-wider text-brandlime">
                ALWAYS-ON · LARGE SURFACES READ BEST
              </p>
            </div>
            <div className="w-44 shrink-0 -rotate-1">
              <PickleballWidget interactive={false} className="p-3" />
            </div>
          </div>
        </div>
      </section>

      {/* Surfaces */}
      <section className="mx-auto w-full max-w-7xl px-4 pb-4 sm:px-6">
        <ChapterLabel index="02" title="Default · Dark · Tinted" />
        <div className="mt-8">
          <SurfaceSwitcher />
        </div>
      </section>

      {/* Add to Home Screen */}
      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6 sm:py-20" id="add">
        <ChapterLabel index="03" title="Add it to your Home Screen" />
        <div className="mt-10 grid gap-5 md:grid-cols-3">
          {STEPS.map((s, i) => (
            <div
              key={s.n}
              className={`rounded-[28px] border border-border bg-surface p-7 shadow-sm ${
                i === 1 ? "md:-translate-y-3 md:rotate-1" : i === 2 ? "md:translate-y-2" : ""
              }`}
            >
              <p className="ghost-num text-6xl font-black leading-none" aria-hidden="true">
                {s.n}
              </p>
              <h3 className="mt-3 text-xl font-bold tracking-tight">{s.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-muted">{s.body}</p>
            </div>
          ))}
        </div>

        <div className="mt-8 grid gap-4 lg:grid-cols-2">
          <div className="rounded-[24px] border border-border bg-surface-2 p-6">
            <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">FACE ID TIP</p>
            <p className="mt-2 text-[15px] leading-relaxed text-muted">
              Editing widgets is faster with Face ID off for the Home Screen —{" "}
              <strong className="text-foreground">Settings → Face ID &amp; Passcode → “Don’t Require Face ID”</strong>{" "}
              is off by default for a reason; turn it back on whenever you prefer the extra lock.
            </p>
          </div>
          <div className="rounded-[24px] border border-border bg-surface-2 p-6">
            <p className="font-mono text-[11px] font-bold tracking-widest text-accent-text">THE HONEST BIT</p>
            <p className="mt-2 text-[15px] leading-relaxed text-muted">
              iOS has <strong className="text-foreground">no API for an app to pin a widget for you</strong> — so
              we never fake a “Pin to Home Screen” switch. You choose it in the picker (30 seconds,
              above), and we read-only detect placement to badge widgets already home.
            </p>
          </div>
        </div>

        <div className="mt-10 flex flex-wrap gap-3">
          <PrimaryPill href="/download/">Get the app →</PrimaryPill>
          <PrimaryPill href="/support/faq/" className="bg-ink hover:bg-black">
            Stuck? FAQ →
          </PrimaryPill>
        </div>
        <p className="mt-6 text-sm text-muted">
          WidgetKit refresh budgets explained:{" "}
          <Link href="/support/faq/#refresh" className="font-semibold text-accent-text hover:underline">
            Why not every 5 minutes? →
          </Link>
        </p>
      </section>
    </main>
  );
}
