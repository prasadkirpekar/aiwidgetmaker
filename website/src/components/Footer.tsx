import Image from "next/image";
import Link from "next/link";
import { SUPPORT_EMAIL } from "@/data/content";
import { ThemeControl } from "./ThemeControl";

const COLUMNS: { title: string; links: { href: string; label: string }[] }[] = [
  {
    title: "Product",
    links: [
      { href: "/features/", label: "Features" },
      { href: "/studio/", label: "Widget Studio" },
      { href: "/plugins/", label: "Plugins & Connectors" },
      { href: "/gallery/", label: "Template Gallery" },
      { href: "/pricing/", label: "Pricing" },
      { href: "/download/", label: "Download" },
    ],
  },
  {
    title: "Resources",
    links: [
      { href: "/guides/", label: "Custom Widget Guides" },
      { href: "/support/", label: "Support & FAQ" },
      { href: "/support/faq/", label: "FAQ" },
      { href: "/byok/", label: "BYOK Providers" },
      { href: "/data-sources/", label: "Data & Remote MCP" },
      { href: "/widgets/", label: "Widget Sizes" },
      { href: "/changelog/", label: "What’s New" },
    ],
  },
  {
    title: "Legal",
    links: [
      { href: "/privacy/", label: "Privacy Policy" },
      { href: "/terms/", label: "Terms" },
      { href: "/contact/", label: "Contact" },
    ],
  },
];

export function Footer() {
  return (
    <footer className="mt-auto bg-ink text-white">
      <div className="mx-auto w-full max-w-6xl px-4 pb-10 pt-14 sm:px-6">
        <div className="grid gap-10 lg:grid-cols-12">
          <div className="lg:col-span-4">
            <div className="flex items-center gap-3">
              <Image
                src="/images/app-icon-64.png"
                alt=""
                width={36}
                height={36}
                className="rounded-[10px]"
              />
              <div>
                <p className="text-base font-bold tracking-tight">AI Widget Maker</p>
                <p className="text-xs text-white/60">
                  Native iOS Widget Studio · Zero Subscriptions
                </p>
              </div>
            </div>
            <p className="mt-5 max-w-xs text-sm leading-relaxed text-white/65">
              Describe a widget in a sentence. Create custom interactive iPhone widgets with AI —
              or start from 142 live templates. Your keys and data stay on your iPhone.
            </p>
            <div className="mt-6">
              <ThemeControl />
            </div>
          </div>

          <nav className="grid grid-cols-2 gap-8 sm:grid-cols-3 lg:col-span-8" aria-label="Footer">
            {COLUMNS.map((col) => (
              <div key={col.title}>
                <h3 className="font-mono text-[11px] font-bold tracking-[0.18em] text-white/50">
                  {col.title.toUpperCase()}
                </h3>
                <ul className="mt-3 space-y-2.5">
                  {col.links.map((l) => (
                    <li key={l.href}>
                      <Link
                        href={l.href}
                        className="text-sm text-white/75 transition hover:text-white"
                      >
                        {l.label}
                      </Link>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </nav>
        </div>

        <p
          aria-hidden="true"
          className="wordmark-outline mt-12 select-none text-center text-[13vw] font-black leading-none tracking-tighter sm:text-[92px]"
        >
          AI Widget Maker
        </p>

        <div className="mt-8 flex flex-wrap items-center justify-between gap-3 border-t border-white/10 pt-6 text-xs text-white/55">
          <p>© 2026 AI Widget Maker · iPhone &amp; iPad · 140+ templates · Zero subscriptions</p>
          <a href={`mailto:${SUPPORT_EMAIL}`} className="transition hover:text-white">
            {SUPPORT_EMAIL}
          </a>
        </div>
      </div>
    </footer>
  );
}
