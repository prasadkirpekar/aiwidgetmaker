import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import { Navbar } from "@/components/Navbar";
import { Footer } from "@/components/Footer";
import "./globals.css";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  metadataBase: new URL("https://aiwidgetmaker.app"),
  title: {
    default: "AI Widget Maker — Describe it. Tap it on your Home Screen.",
    template: "%s | AI Widget Maker",
  },
  description:
    "Describe any iOS Home Screen or Lock Screen widget in plain English. Native SwiftUI & WidgetKit rendering, interactive AppIntents, offline Template Gallery, and BYOK (Anthropic, Gemini, OpenAI) — free forever, zero subscriptions.",
  alternates: {
    canonical: "/",
  },
  openGraph: {
    title: "AI Widget Maker — Describe it. Tap it on your Home Screen.",
    description:
      "Native iOS 17+ widget studio. Design interactive Home Screen and Lock Screen widgets on-device or with your own Anthropic, Gemini, or OpenAI key. Free forever, zero subscriptions.",
    url: "https://aiwidgetmaker.app",
    siteName: "AI Widget Maker",
    type: "website",
    images: [
      {
        url: "/images/app-icon.png",
        width: 1024,
        height: 1024,
        alt: "AI Widget Maker app icon",
      },
    ],
  },
  icons: {
    icon: "/favicon.ico",
    apple: "/images/icon-180.png",
  },
};

/* Resolves System | Light | Dark before first paint (no theme flash). */
const themeInitScript = `(function(){try{var m=localStorage.getItem('aiwm-theme-mode');var mode=(m==='light'||m==='dark'||m==='system')?m:'system';var dark=mode==='dark'||(mode==='system'&&window.matchMedia&&window.matchMedia('(prefers-color-scheme: dark)').matches);document.documentElement.dataset.theme=dark?'dark':'light';document.documentElement.dataset.appearance=mode;}catch(e){document.documentElement.dataset.theme='light';}})();`;

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      suppressHydrationWarning
      className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}
    >
      <head>
        <script dangerouslySetInnerHTML={{ __html: themeInitScript }} />
      </head>
      <body className="flex min-h-full flex-col bg-background text-foreground">
        <Navbar />
        <div className="flex flex-1 flex-col">{children}</div>
        <Footer />
      </body>
    </html>
  );
}
