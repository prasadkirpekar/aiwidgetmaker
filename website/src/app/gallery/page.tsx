import type { Metadata } from "next";
import Link from "next/link";
import { MeetingWidget, WaterWidget } from "@/components/widgets";
import { Breadcrumb, ChapterLabel, MosaicStrip, PageTitle, PrimaryPill } from "@/components/mosaic";
import { GalleryExplorer } from "@/components/interactive";

export const metadata: Metadata = {
  title: "Template Gallery",
  description:
    "Eight offline starter templates — Water Tracker, Pickleball, Meeting Prep, Launch Countdown, GitHub, Remote MCP, Health, and Run Window. Free forever.",
};

export default function GalleryPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "GALLERY" }]} />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="Start with a"
              highlight="template."
              sub="Works offline with zero keys — customize any template with AI, or use it exactly as it is. Free forever, no account."
            />
          </div>
          <div className="hidden rotate-2 lg:col-span-5 lg:block">
            <MeetingWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-7xl px-4 py-14 sm:px-6 sm:py-16">
        <GalleryExplorer />
      </section>

      <section className="mx-auto w-full max-w-7xl px-4 pb-20 sm:px-6">
        <ChapterLabel index="02" title="Why templates, not downloads" />
        <div className="mt-8 grid gap-8 lg:grid-cols-12">
          <div className="lg:col-span-5">
            <div className="-rotate-1">
              <WaterWidget />
            </div>
            <p className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
              ↑ EVERY TEMPLATE ABOVE IS LIVE — TAP IT
            </p>
          </div>
          <div className="space-y-5 text-[15px] leading-relaxed text-muted lg:col-span-7">
            <p>
              Every gallery template is a declarative spec rendered by the same pre-compiled
              SwiftUI components as your Home Screen widgets. Nothing downloads executable
              code, nothing runs JavaScript, and nothing needs a network connection —{" "}
              <strong className="text-foreground">Use Template</strong> adds it in seconds.
            </p>
            <p>
              Want it yours? <strong className="text-foreground">Customize</strong> loads the
              template straight into the Studio chat, where you can reword it, resize it,
              bind a data source, or change its palette — then pin the result.
            </p>
            <div className="flex flex-wrap gap-3 pt-2">
              <PrimaryPill href="/studio/">Open the Studio →</PrimaryPill>
              <PrimaryPill href="/gallery/water-tracker/" className="bg-ink hover:bg-black">
                See a template up close
              </PrimaryPill>
            </div>
            <p className="text-sm">
              New to widgets?{" "}
              <Link href="/widgets/" className="font-semibold text-accent-text hover:underline">
                See every size on the Home Screen guide →
              </Link>
            </p>
          </div>
        </div>
      </section>
    </main>
  );
}
