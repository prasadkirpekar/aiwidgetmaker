import type { Metadata } from "next";
import Link from "next/link";
import { SUPPORT_EMAIL } from "@/data/content";
import { Breadcrumb, MosaicStrip, PageTitle, Sticker } from "@/components/mosaic";
import { ContactForm } from "@/components/interactive";
import { PickleballWidget } from "@/components/widgets";

import { pageMeta } from "@/lib/seo";

export const metadata: Metadata = pageMeta({
  title: "Contact",
  description:
    "Email the AI Widget Maker team at support@aiwidgetmaker.app for custom widget help, BYOK questions, and privacy requests.",
  path: "/contact/",
});

export default function ContactPage() {
  return (
    <main className="flex-1">
      <MosaicStrip>
        <Breadcrumb
          items={[
            { label: "SUPPORT", href: "/support/" },
            { label: "CONTACT" },
          ]}
        />
        <div className="mt-8 grid items-end gap-8 lg:grid-cols-12">
          <div className="lg:col-span-7">
            <PageTitle
              title="Say hello."
              sub="Widget trouble, a BYOK question, or a privacy concern — write to a human. The form below simply opens your mail app with your message pre-filled."
            />
            <div className="mt-6 flex flex-wrap gap-2">
              <Sticker tone="ink">✉ {SUPPORT_EMAIL}</Sticker>
              <Sticker>REPLIES FROM THE APP TEAM</Sticker>
            </div>
          </div>
          <div className="hidden lg:col-span-5 lg:block">
            <PickleballWidget interactive={false} />
          </div>
        </div>
      </MosaicStrip>

      <section className="mx-auto w-full max-w-6xl px-4 py-16 sm:px-6">
        <div className="grid gap-10 lg:grid-cols-12">
          <div className="lg:col-span-4">
            <div className="lg:sticky lg:top-36">
              <h2 className="text-xl font-bold tracking-tight">Before you write</h2>
              <ul className="mt-3 space-y-2.5 text-[15px] text-muted">
                <li>
                  <Link href="/support/faq/" className="font-semibold text-accent-text hover:underline">
                    FAQ →
                  </Link>{" "}
                  covers adding widgets, refresh limits, BYOK, and offline errors.
                </li>
                <li>
                  <Link href="/widgets/#add" className="font-semibold text-accent-text hover:underline">
                    Home Screen guide →
                  </Link>{" "}
                  for picker steps and sizes.
                </li>
                <li>
                  <Link href="/privacy/" className="font-semibold text-accent-text hover:underline">
                    Privacy Policy →
                  </Link>{" "}
                  for exactly what never leaves your iPhone.
                </li>
              </ul>
              <div className="mt-7 rounded-[24px] border border-success/30 bg-success-soft p-6">
                <h3 className="font-bold text-success">Tip for faster replies</h3>
                <p className="mt-1.5 text-sm leading-relaxed text-muted">
                  Include your widget’s name, what you tapped/expected, and whether it’s a
                  Local or BYOK widget. Screenshots welcome.
                </p>
              </div>
              <p className="mt-5 text-sm text-muted">
                Prefer reviews? App Store ratings help other iPhone users find the studio — thank you.
              </p>
            </div>
          </div>
          <div className="lg:col-span-8">
            <ContactForm />
          </div>
        </div>
      </section>
    </main>
  );
}
