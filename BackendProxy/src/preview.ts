// Shared self-contained visual widget preview renderer.
// Source CSS/JS live in BackendProxy/preview-src/ and are pre-minified into previewAssets.ts
// via `bun BackendProxy/scripts/minify-preview.ts`.

import { MINIFIED_CSS, MINIFIED_JS_TEMPLATE } from "./previewAssets";
import { THEME_SWATCHES } from "./themes";

export const PREVIEW_RESOURCE_URI = "ui://ai-widget-maker/preview.html";
export const PREVIEW_MIME_TYPE = "text/html;profile=mcp-app";
export const APP_STORE_URL = "https://apps.apple.com/us/app/ai-widget-maker/id6847517404";

export interface PreviewPayload {
  id: string;
  title: string;
  import_url: string;
  deep_link?: string;
  expires_at?: string;
  spec: Record<string, unknown>;
  initialSnapshot?: Record<string, unknown>;
  state?: Record<string, unknown>;
  previewV2?: {
    spec: Record<string, unknown>;
    state: Record<string, unknown>;
  };
}

const STANDALONE_FONTS_LINK =
  '<link rel="preconnect" href="https://fonts.googleapis.com">' +
  '<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>' +
  '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600;700&family=Courier+Prime:wght@400;700&family=Inter:wght@400;500;600;700;800&family=Jost:wght@400;500;600;700;800&family=Marcellus&family=Merriweather:wght@400;700&family=Noto+Serif:wght@400;600;700&family=Nunito:wght@500;600;700;800&family=Nunito+Sans:wght@400;600;700;800&family=Roboto+Mono:wght@400;600;700&display=swap">' +
  '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL,GRAD@20..48,600,1,0">';

function safeJsonForScript(obj: unknown): string {
  return JSON.stringify(obj)
    .replace(/</g, "\\u003c")
    .replace(/>/g, "\\u003e")
    .replace(/&/g, "\\u0026")
    .replace(/\u2028/g, "\\u2028")
    .replace(/\u2029/g, "\\u2029");
}

function escapeTitle(raw: string): string {
  return raw
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

const PRECOMPILED_JS = MINIFIED_JS_TEMPLATE.replace(
  "__AWM_THEMES__",
  safeJsonForScript(THEME_SWATCHES)
);

export function buildPreviewAppHTML(
  initialPayload?: PreviewPayload,
  options?: { standalone?: boolean }
): string {
  const standalone = Boolean(options?.standalone);
  const title = escapeTitle(initialPayload?.title || "Widget Preview");
  const initialJson = initialPayload ? safeJsonForScript(initialPayload) : "";
  const bodyCls = standalone ? "standalone" : "embedded";

  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${title} — AI Widget Maker</title>${
    standalone
      ? `<meta property="og:title" content="${title} — AI Widget Maker"><meta property="og:description" content="Tap to open this native iOS widget in AI Widget Maker.">${STANDALONE_FONTS_LINK}`
      : ""
  }<style>${MINIFIED_CSS}</style></head><body class="${bodyCls}"><main class="shell"><div id="loading" class="loading">Rendering widget preview…</div><div id="previewRoot" style="display:none"><div class="topbar"><div class="meta-wrap"><div id="widgetTitle" class="wname">${title}</div><div id="famLabel" class="wsub">Preview</div></div><div class="sizes" role="tablist" aria-label="Widget size"><button class="sz-btn" data-fam="small" type="button">S</button><button class="sz-btn active" data-fam="medium" type="button">M</button><button class="sz-btn" data-fam="large" type="button">L</button></div></div><div id="widgetMount" class="stage"><div id="widgetSizer" class="widget-sizer"></div></div><div id="dateSimBar" class="date-sim"><span>Preview date</span><div style="display:flex;gap:6px;align-items:center"><input id="dateSimInput" type="date" aria-label="Simulated date"><button id="dateSimReset" type="button">Today</button></div></div><div class="actions"><a id="openBtn" class="act act-primary" href="${APP_STORE_URL}" target="_blank" rel="noopener">Open in AI Widget Maker</a><button id="copyBtn" class="act act-secondary" type="button">Copy Link</button></div>${
    standalone
      ? `<a class="store-link" href="${APP_STORE_URL}">Don't have the app? Download on App Store</a>`
      : `<div class="note">Interactive web preview · Exact iOS WidgetKit frames</div>`
  }</div></main>${
    initialJson ? `<script id="initial-data" type="application/json">${initialJson}</script>` : ""
  }<script>window.__AWM_STANDALONE=${standalone ? "true" : "false"};</script><script>${PRECOMPILED_JS}</script></body></html>`;
}
