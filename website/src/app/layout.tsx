import type { Metadata } from "next";
import Script from "next/script";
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
    default: "AI Widget Maker — Create Custom Interactive Widgets with AI",
    template: "%s | AI Widget Maker",
  },
  description:
    "Describe a widget in a sentence to create custom interactive iPhone widgets with AI. 142 live templates, ChatGPT & Claude import, zero subscriptions.",
  alternates: {
    canonical: "/",
  },
  openGraph: {
    title: "AI Widget Maker — Create Custom Interactive Widgets with AI",
    description:
      "Describe a widget in a sentence to create custom interactive iPhone widgets with AI — in any language. 142 live templates, zero subscriptions.",
    url: "https://aiwidgetmaker.app/",
    siteName: "AI Widget Maker",
    type: "website",
    images: [
      {
        url: "/images/og-cover.png",
        width: 1200,
        height: 630,
        alt: "AI Widget Maker — Create custom interactive iPhone widgets with AI",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: "AI Widget Maker — Create Custom Interactive Widgets with AI",
    description:
      "Describe a widget in a sentence to create custom interactive iPhone widgets with AI — in any language. 142 live templates, zero subscriptions.",
    images: ["/images/og-cover.png"],
  },
  icons: {
    icon: "/favicon.ico",
    apple: "/images/icon-180.png",
  },
  itunes: {
    appId: "6847517404",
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
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link
          rel="stylesheet"
          href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600;700&family=Courier+Prime:wght@400;700&family=Inter:wght@400;500;600;700;800&family=Jost:wght@400;500;600;700;800&family=Marcellus&family=Merriweather:wght@400;700&family=Noto+Serif:wght@400;600;700&family=Nunito:wght@500;600;700;800&family=Nunito+Sans:wght@400;600;700;800&family=Roboto+Mono:wght@400;600;700&display=swap"
        />
        <link
          rel="stylesheet"
          href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL,GRAD@20..48,600,1,0"
        />
        <script dangerouslySetInnerHTML={{ __html: themeInitScript }} />
        <Script id="ms-clarity" strategy="afterInteractive">
          {`(function(c,l,a,r,i,t,y){c[a]=c[a]||function(){(c[a].q=c[a].q||[]).push(arguments)};t=l.createElement(r);t.async=1;t.src="https://www.clarity.ms/tag/"+i;y=l.getElementsByTagName(r)[0];y.parentNode.insertBefore(t,y);})(window, document, "clarity", "script", "zwxhkdhr9n");`}
        </Script>
        <Script
          id="google-tag-manager"
          src="https://www.googletagmanager.com/gtm.js?id=GTM-5CX5XZKQ"
          strategy="afterInteractive"
        />
        <Script id="google-analytics" strategy="afterInteractive">
          {`window.dataLayer = window.dataLayer || [];
function gtag(){dataLayer.push(arguments);}
gtag('js', new Date());`}
        </Script>
      </head>
      <body className="flex min-h-full flex-col bg-background text-foreground">
        <Navbar />
        <div className="flex flex-1 flex-col">{children}</div>
        <Footer />
      </body>
    </html>
  );
}
