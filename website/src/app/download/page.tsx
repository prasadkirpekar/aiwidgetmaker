import type { Metadata } from "next";
import Link from "next/link";
import { CountdownWidget, MeetingWidget, WaterWidget } from "@/components/widgets";
import { Breadcrumb, ChapterLabel, PrimaryPill, Sticker } from "@/components/mosaic";
import { PickerToggle } from "@/components/interactive";
import { APP_STORE_URL } from "@/data/content";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Download AI Widget Maker for iOS",
  description:
    "Download AI Widget Maker for iPhone and iPad. Describe a widget in a sentence to create custom interactive widgets with AI — zero subscriptions.",
  path: "/download/",
});

const STEPS = [
  ["Open the Studio", "Describe a widget, or pick a starter prompt. No account, no key needed."],
  ["Describe or pick a template", "Any language in, live interactive widget out — validated before it renders."],
  ["Add it via the picker", "Long-press Home Screen → Edit → AI Widget Maker → Add Widget → Edit Widget to choose."],
  ["Tap it on your Home Screen", "+1 water, toggle a task, or log a win — updates instantly without opening the app."],
];

export default function DownloadPage() {
  return (
    <main className="flex-1">
      {/* Mosaic hero (compact) */}
      <section className="wallpaper relative overflow-hidden border-b border-border">
        <div
          aria-hidden="true"
          className="pointer-events-none absolute inset-0 opacity-40"
          style={{
            backgroundImage: "radial-gradient(var(--surface-3) 1.5px, transparent 1.5px)",
            backgroundSize: "30px 30px",
          }}
        />
        <div className="relative mx-auto w-full max-w-6xl px-4 pb-14 pt-36 sm:px-6 sm:pt-44">
          <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "DOWNLOAD" }]} />
          <div className="mt-8 grid items-center gap-10 lg:grid-cols-12">
            <div className="relative z-10 lg:col-span-7">
              <Sticker tone="blue">● NATIVE iOS · IPHONE &amp; IPAD</Sticker>
              <h1 className="mt-5 text-[44px] font-black leading-[1.12] tracking-[-0.03em] sm:text-6xl lg:text-7xl">
                Your Home Screen is{" "}
                <span className="inline-block whitespace-nowrap rounded-[14px] bg-cobalt px-3 py-0.5 text-white">
                  the app.
                </span>
              </h1>
              <p className="mt-5 max-w-lg text-lg leading-relaxed text-muted">
                Install AI Widget Maker, describe a widget in a sentence, and tap it right
                from your Home Screen.
              </p>
              <div className="mt-8 flex flex-wrap items-center gap-3">
                <PrimaryPill href={APP_STORE_URL}>Download on the App Store</PrimaryPill>
                <PrimaryPill href="/studio/" className="bg-ink hover:bg-black">
                  See the Studio first →
                </PrimaryPill>
              </div>
              <p className="mt-3 font-mono text-[11px] font-semibold tracking-wider text-muted">
                LIVE ON THE APP STORE · FREE TO DOWNLOAD
              </p>
              <div className="mt-6 flex flex-wrap gap-2">
                <Sticker>IOS 17+</Sticker>
                <Sticker>IPHONE &amp; IPAD</Sticker>
                <Sticker>140+ TEMPLATES</Sticker>
                <Sticker tone="lime">NO SUBSCRIPTION</Sticker>
              </div>
            </div>
            <div className="hidden space-y-5 lg:col-span-5 lg:block" aria-hidden="true">
              <div className="">
                <MeetingWidget interactive={false} />
              </div>
              <div className="">
                <CountdownWidget interactive={false} />
              </div>
            </div>
            <div className="relative z-10 max-w-sm lg:hidden">
              <WaterWidget />
            </div>
          </div>
        </div>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6" id="install">
        <ChapterLabel index="01" title="Free means free" />
        <div className="mt-8 grid gap-4 sm:grid-cols-3">
          {[
            ["Local Builder", "Build widgets offline on-device. No key, no account, no meter running."],
            ["Template Gallery", "140+ templates — Use free, or Customize in the Studio."],
            ["BYOK (optional)", "$0 app fee forever. Your key in Keychain, billed by your provider only."],
          ].map(([t, b]) => (
            <div key={t} className="rounded-[24px] border border-border bg-surface p-6 shadow-sm">
              <h2 className="text-lg font-bold tracking-tight">{t}</h2>
              <p className="mt-2 text-sm leading-relaxed text-muted">{b}</p>
            </div>
          ))}
        </div>
        <p className="mt-4 text-sm text-muted">
          Full comparison: <Link href="/pricing/" className="font-semibold text-accent-text hover:underline">Pricing →</Link>
        </p>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-16 sm:px-6">
        <ChapterLabel index="02" title="Install → Home Screen in 2 minutes" />
        <div className="mt-10 grid gap-5 md:grid-cols-2 lg:grid-cols-4">
          {STEPS.map(([t, b], i) => (
            <div
              key={t}
              className={`rounded-[28px] border border-border bg-surface p-6 shadow-sm ${
                i % 2 === 1 ? "lg:translate-y-4" : ""
              }`}
            >
              <p className="ghost-num text-5xl font-black leading-none" aria-hidden="true">
                {i + 1}
              </p>
              <h3 className="mt-3 text-lg font-bold tracking-tight">{t}</h3>
              <p className="mt-1.5 text-sm leading-relaxed text-muted">{b}</p>
            </div>
          ))}
        </div>
        <p className="mt-6 text-sm text-muted">
          Picker walkthrough with true-scale sizes:{" "}
          <Link href="/widgets/#add" className="font-semibold text-accent-text hover:underline">
            Widget Sizes &amp; Home Screen guide →
          </Link>
        </p>
      </section>

      <section className="mx-auto w-full max-w-6xl px-4 pb-20 sm:px-6">
        <ChapterLabel index="03" title="You choose what shows in the picker" />
        <div className="mt-8 grid items-center gap-8 lg:grid-cols-2">
          <PickerToggle />
          <p className="text-[15px] leading-relaxed text-muted">
            Every widget you make has a <strong className="text-foreground">Show in Widget Picker</strong> switch.
            On = it appears when you long-press your Home Screen and add a widget. Off = it stays
            editable in the app but out of the picker, so your gallery stays tidy. Placement is
            detected read-only — widgets already on your Home Screen get a “Detected on Home Screen” badge.
          </p>
        </div>
        <div className="mt-12 flex flex-wrap items-center justify-between gap-5 rounded-[28px] bg-brandlime p-8 text-limeink">
          <div>
            <h2 className="text-2xl font-black tracking-tight">Ready when you are</h2>
            <p className="mt-1 text-sm text-limeink/75">Free to download · Requires iOS 17 or later · Zero subscriptions</p>
          </div>
          <div className="flex flex-wrap gap-3">
            <PrimaryPill href={APP_STORE_URL} className="bg-ink hover:bg-black">
              Download on the App Store
            </PrimaryPill>
            <PrimaryPill href="/changelog/" className="bg-white text-limeink hover:bg-white/85">
              What’s new →
            </PrimaryPill>
          </div>
        </div>
      </section>
    </main>
  );
}
