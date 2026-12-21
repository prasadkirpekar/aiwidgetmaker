import type { Metadata } from "next";
import Link from "next/link";
import { MeetingWidget, WaterWidget } from "@/components/widgets";
import { Breadcrumb, MosaicStrip, PrimaryPill } from "@/components/mosaic";
import { SUPPORT_EMAIL } from "@/data/content";

export const metadata: Metadata = {
  title: "Support & FAQ",
  description:
    "Help with AI Widget Maker: adding widgets, refresh limits, BYOK keys, data sources, offline use, and privacy.",
};

const TOPICS = [
  {
    n: "01",
    title: "Add a widget to your Home Screen",
    body: "Long-press → Edit → search AI Widget Maker → Add Widget → Edit Widget to choose your design.",
    href: "/widgets/#add",
  },
  {
    n: "02",
    title: "Refresh & WidgetKit limits",
    body: "Why cadences are Auto (30–60 min), Hourly, or Manual — and the 7-day pause explained.",
    href: "/support/faq/#refresh",
  },
  {
    n: "03",
    title: "BYOK keys & providers",
    body: "Keychain-only keys, direct requests, dual Builder/Refresh models, and 401 recovery.",
    href: "/byok/",
  },
  {
    n: "04",
    title: "Data sources, tokens & Remote MCP",
    body: "Calendar, Health, Open-Meteo, PATs, and stateless read-only MCP over POST.",
    href: "/data-sources/",
  },
  {
    n: "05",
    title: "Offline, errors & cached widgets",
    body: "429 rate limits, timeouts, and locked devices — widgets keep last good data, always.",
    href: "/support/faq/#offline-errors",
  },
  {
    n: "06",
    title: "Privacy & your keys",
    body: "What never leaves your iPhone, consent before AI, and no tracking SDKs. Full policy linked.",
    href: "/privacy/",
  },
];

export default function SupportPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb items={[{ label: "HOME", href: "/" }, { label: "SUPPORT" }]} />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <h1 className="text-[52px] font-black leading-[1.12] tracking-[-0.03em] sm:text-7xl">
              Help,{" "}
              <span className="inline-block rounded-[14px] bg-brandlime px-3 py-0.5 text-limeink">humanly.</span>
            </h1>
            <p className="mt-5 max-w-xl text-lg leading-relaxed text-muted">
              Straight answers about widgets, refresh limits, keys, and privacy — and a real
              inbox at the bottom.
            </p>
            <a
              href={`mailto:${SUPPORT_EMAIL}`}
              className="mt-7 inline-flex min-h-[52px] items-center gap-2 rounded-full bg-ink px-7 text-base font-semibold text-white shadow-md transition hover:bg-black"
            >
              ✉ {SUPPORT_EMAIL}
            </a>
          </div>
          <div className="hidden rotate-2 lg:col-span-5 lg:block">
            <WaterWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-7xl px-4 py-16 sm:px-6">
        <div className="grid gap-12 lg:grid-cols-12">
          <div className="lg:col-span-8">
            <div>
              {TOPICS.map((t) => (
                <Link
                  key={t.n}
                  href={t.href}
                  className="group grid gap-2 border-t border-border py-7 transition hover:bg-surface sm:grid-cols-[72px_1fr_auto] sm:items-center sm:gap-5 sm:px-4"
                >
                  <span className="ghost-num text-4xl font-black leading-none" aria-hidden="true">
                    {t.n}
                  </span>
                  <span>
                    <span className="block text-xl font-bold tracking-tight group-hover:text-accent-text">
                      {t.title}
                    </span>
                    <span className="mt-1 block max-w-lg text-sm leading-relaxed text-muted">{t.body}</span>
                  </span>
                  <span
                    aria-hidden="true"
                    className="hidden h-11 w-11 items-center justify-center rounded-full border border-border bg-surface text-lg font-bold text-accent-text transition group-hover:bg-accent group-hover:text-white sm:flex"
                  >
                    →
                  </span>
                </Link>
              ))}
            </div>
          </div>

          <aside className="lg:col-span-4">
            <div className="lg:sticky lg:top-36">
              <div className="-rotate-1">
                <MeetingWidget interactive={false} />
              </div>
              <div className="mt-5 rounded-[24px] border border-border bg-surface p-6 shadow-sm">
                <h2 className="text-lg font-bold tracking-tight">Still stuck?</h2>
                <p className="mt-1.5 text-sm leading-relaxed text-muted">
                  Most issues fix themselves in the Studio: adjust the cadence, re-test the
                  key, or switch a source to read-only. If not, email us with your widget name.
                </p>
                <p className="mt-3 font-mono text-[11px] font-bold tracking-wider text-muted">
                  WE REPLY FROM THE APP TEAM · NO TICKET PORTAL
                </p>
                <div className="mt-4 flex flex-wrap gap-2.5">
                  <PrimaryPill href="/contact/">Contact form</PrimaryPill>
                  <PrimaryPill href="/support/faq/" className="bg-ink hover:bg-black">
                    Full FAQ
                  </PrimaryPill>
                </div>
              </div>
              <p className="mt-5 text-sm text-muted">
                Legal:{" "}
                <Link href="/privacy/" className="font-semibold text-accent-text hover:underline">Privacy</Link>
                {" · "}
                <Link href="/terms/" className="font-semibold text-accent-text hover:underline">Terms</Link>
              </p>
            </div>
          </aside>
        </div>
      </section>
    </main>
  );
}
