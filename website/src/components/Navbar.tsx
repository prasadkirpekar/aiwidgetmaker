"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";

const NAV_LINKS = [
  { href: "/features/", label: "Features" },
  { href: "/studio/", label: "Studio" },
  { href: "/plugins/", label: "Plugins" },
  { href: "/gallery/", label: "Gallery" },
  { href: "/pricing/", label: "Pricing" },
  { href: "/support/", label: "Support" },
];

export function Navbar() {
  const [menuOpen, setMenuOpen] = useState(false);
  const pathname = usePathname();
  const firstRender = useRef(true);

  /* Route changes land at the top instantly (hash anchors keep smooth behaviour). */
  useEffect(() => {
    if (firstRender.current) {
      firstRender.current = false;
      return;
    }
    if (window.location.hash) return;
    const root = document.documentElement;
    const prev = root.style.scrollBehavior;
    root.style.scrollBehavior = "auto";
    window.scrollTo(0, 0);
    root.style.scrollBehavior = prev;
  }, [pathname]);

  const isActive = (href: string) =>
    href === "/support/"
      ? pathname.startsWith("/support") || pathname.startsWith("/contact")
      : pathname.startsWith(href.replace(/\/$/, ""));

  return (
    <header className="pointer-events-none fixed inset-x-0 top-3 z-50 flex justify-center px-3 sm:top-5 sm:px-6">
      <div className="pointer-events-auto w-full max-w-6xl">
        <div className="flex items-center justify-between gap-2 rounded-full border border-border bg-surface/85 py-2 pl-3 pr-2 shadow-[0_10px_36px_rgba(15,23,42,0.14)] backdrop-blur-xl sm:pl-4">
          <Link href="/" className="flex shrink-0 items-center gap-2.5" aria-label="AI Widget Maker — home">
            <Image
              src="/images/app-icon-64.png"
              alt=""
              width={34}
              height={34}
              className="rounded-[10px] shadow-sm"
            />
            <span className="hidden text-[15px] font-bold tracking-tight min-[420px]:inline">
              AI Widget Maker
            </span>
          </Link>

          <nav className="hidden items-center gap-1 md:flex" aria-label="Primary">
            {NAV_LINKS.map((link) => (
              <Link
                key={link.href}
                href={link.href}
                aria-current={isActive(link.href) ? "page" : undefined}
                className={`rounded-full px-3.5 py-2 text-sm font-semibold transition ${
                  isActive(link.href)
                    ? "bg-accent-soft text-accent-text"
                    : "text-muted hover:bg-surface-2 hover:text-foreground"
                }`}
              >
                {link.label}
              </Link>
            ))}
          </nav>

          <div className="flex shrink-0 items-center gap-1.5">
            <Link
              href="/download/"
              className="inline-flex min-h-10 items-center rounded-full bg-accent px-4 text-sm font-semibold text-white shadow-sm transition hover:bg-accent-hover sm:px-5"
            >
              Get for iOS
            </Link>
            <button
              type="button"
              onClick={() => setMenuOpen((open) => !open)}
              aria-expanded={menuOpen}
              aria-controls="mobile-nav"
              aria-label={menuOpen ? "Close menu" : "Open menu"}
              className="inline-flex h-10 w-10 items-center justify-center rounded-full border border-border bg-surface text-foreground md:hidden"
            >
              <span aria-hidden="true" className="text-base leading-none">
                {menuOpen ? "✕" : "☰"}
              </span>
            </button>
          </div>
        </div>

        {menuOpen && (
          <nav
            id="mobile-nav"
            aria-label="Mobile"
            className="mt-2 rounded-[28px] border border-border bg-surface/95 p-3 shadow-xl backdrop-blur-xl md:hidden"
          >
            <ul className="flex flex-col">
              {NAV_LINKS.map((link) => (
                <li key={link.href}>
                  <Link
                    href={link.href}
                    onClick={() => setMenuOpen(false)}
                    className="block rounded-full px-4 py-3 text-[15px] font-semibold text-foreground transition hover:bg-surface-2"
                  >
                    {link.label}
                  </Link>
                </li>
              ))}
              <li>
                <Link
                  href="/download/"
                  onClick={() => setMenuOpen(false)}
                  className="mt-1 block rounded-full bg-accent px-4 py-3 text-center text-[15px] font-semibold text-white"
                >
                  Get for iOS
                </Link>
              </li>
            </ul>
          </nav>
        )}
      </div>
    </header>
  );
}
