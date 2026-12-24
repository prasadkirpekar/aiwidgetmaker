import type { Metadata } from "next";
import Link from "next/link";
import { APP_STORE_URL } from "@/data/content";
import {
  CountdownWidget,
  MeetingWidget,
  PickleballWidget,
  WaterWidget,
} from "@/components/widgets";
import { StudioDemo } from "@/components/StudioDemo";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill } from "@/components/mosaic";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Custom Widget Studio Preview",
  description:
    "Try our interactive custom widget studio preview — switch sizes and themes, tap live buttons, and build custom iPhone widgets on iOS.",
  path: "/studio/",
});

export default function StudioPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "STUDIO" }]} />
        <div className="mt-8">
          <PageTitle
            title="What should we"
            highlight="build?"
            sub="Pick a prompt below to feel how the iPhone Studio works — tap the live widget, switch sizes, and tweak the style in one tap."
          />
        </div>
      </MosaicStrip>

      {/* Interactive simulated Studio breaking over a cobalt band */}
      <section className="relative">
        <div className="absolute inset-x-0 bottom-0 top-1/2 bg-cobalt" aria-hidden="true" />
        <div className="relative mx-auto w-full max-w-6xl px-4 py-12 sm:px-6 sm:py-16">
          <StudioDemo />
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6 sm:py-20">
        <ChapterLabel index="01" title="Start from a sentence" />
        <div className="mt-10 grid gap-8 lg:grid-cols-12">
          <div className="grid items-start gap-5 sm:grid-cols-2 lg:col-span-7">
            <WaterWidget />
            <PickleballWidget />
            <CountdownWidget />
            <MeetingWidget />
          </div>
          <div className="space-y-6 lg:col-span-5">
            {[
              {
                n: "1.1",
                t: "Checked before it appears",
                b: "Every widget is automatically checked for crisp readability, clean spacing, and safety before it ever reaches your Home Screen.",
              },
              {
                n: "1.2",
                t: "Edit in place, live preview",
                b: "Refine with quick chips (Midnight look, Larger text, Change color) or just say what to change. Sizes and Light/Dark/Tinted looks update instantly.",
              },
              {
                n: "1.3",
                t: "Build inside the app — or from chat",
                b: "Use built-in Widget AI (9 free starter credits), connect your own API key, or import a widget straight from ChatGPT, Claude, or Gemini.",
              },
            ].map((c) => (
              <div key={c.n} className="border-t border-border pt-5">
                <p className="font-mono text-xs font-bold text-accent-text">{c.n}</p>
                <h3 className="mt-1 text-xl font-bold tracking-tight">{c.t}</h3>
                <p className="mt-1.5 text-[15px] leading-relaxed text-muted">{c.b}</p>
              </div>
            ))}
            <div className="flex flex-wrap gap-3 pt-2">
              <PrimaryPill href={APP_STORE_URL}>Build your own on iPhone</PrimaryPill>
              <PrimaryPill href="/gallery/" className="bg-ink hover:bg-black">
                Browse 140+ templates →
              </PrimaryPill>
            </div>
            <p className="text-sm text-muted">
              Already use ChatGPT, Claude, or Gemini?{" "}
              <Link href="/plugins/" className="font-semibold text-accent-text hover:underline">
                Connect in one step →
              </Link>
            </p>
          </div>
        </div>
      </section>
    </main>
  );
}
