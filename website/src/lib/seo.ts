import type { Metadata } from "next";

export const SITE_URL = "https://aiwidgetmaker.app";
export const SITE_NAME = "AI Widget Maker";
export const OG_IMAGE = {
  url: "/images/og-cover.png",
  width: 1200,
  height: 630,
  alt: "AI Widget Maker — Create custom interactive iPhone widgets with AI",
};

export function pageMeta({
  title,
  description,
  path,
  absoluteTitle = false,
}: {
  title: string;
  description: string;
  path: string;
  absoluteTitle?: boolean;
}): Metadata {
  const normalized = path.startsWith("/") ? path : `/${path}`;
  const fullPath = normalized.endsWith("/") ? normalized : `${normalized}/`;
  const url = `${SITE_URL}${fullPath}`;
  const fullTitle = absoluteTitle ? title : `${title} | ${SITE_NAME}`;
  return {
    title: absoluteTitle ? { absolute: title } : title,
    description,
    alternates: { canonical: fullPath },
    openGraph: {
      title: fullTitle,
      description,
      url,
      siteName: SITE_NAME,
      type: "website",
      images: [OG_IMAGE],
    },
    twitter: {
      card: "summary_large_image",
      title: fullTitle,
      description,
      images: [OG_IMAGE.url],
    },
  };
}
