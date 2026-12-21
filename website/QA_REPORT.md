# AIWidgetMaker Website — QA Report (Chrome)

- **Date/time:** 2026-12-16 ~16:00–16:40 JST
- **Site:** `website/` — Next.js 16.5.2 (Turbopack), React 19, static export (`output: "export"`)
- **Tested builds:**
  - Dev server `npm run dev` → http://localhost:3000
  - Production export `out/` → http://localhost:3001 (`python3 -m http.server 3001 --directory out`)
- **Browser:** In-app Chromium (OpenCode browser) for interactive tests + real Google Chrome headless
  (`/Applications/Google Chrome.app`) for desktop/mobile/dark screenshots
- **Screenshots:** `qa-chrome/final-desktop-home.png`, `final-mobile-home.png`, `final-support.png`,
  `final-privacy.png` (real Chrome, current build). Interactive captures were taken in the in-app
  browser throughout (hero, showcase tabs, lightbox, dev-server error page).

> ⚠️ **Moving target warning:** the source tree was edited *concurrently during this test*
> (files changed at 16:25, 16:31 and 16:36 JST, `out/` rebuilt each time). Every finding below
> was re-verified against the final source snapshot (`page.tsx`/`WidgetShowcase.tsx` 16:36:11,
> `AppScreenshots.tsx` 16:31:32, `out/index.html` 16:36:32). Features that existed only in
> intermediate versions are marked as such.

---

## Broken features (current version)

### 1. [HIGH] "Download on the App Store" button goes nowhere
- Hero CTA labelled **Download on the App Store** links to `#pricing` (`src/app/page.tsx:37-47`).
  Clicking it only smooth-scrolls to the pricing section; no App Store URL exists anywhere in the site.
- Navbar **Get for iOS** links to `/#download`, which is just the hero CTA container itself
  (`page.tsx:35`) — clicking it scrolls back to the hero buttons. Dead-end loop.
- **Fix:** point both at the real App Store listing URL (or remove/disable until listed).

### 2. [MEDIUM-HIGH] No navigation on mobile (<768px)
- Header nav is `hidden md:flex` (`src/components/Navbar.tsx:19`) and there is **no hamburger/menu
  button anywhere** in the header.
- Verified at 320/360/390px viewports: nav `display:none`, 0 buttons in `<header>`. Phones/tablets
  portrait cannot reach Features / Widget Studio / Pricing / Support from the header
  (footer only has Support & FAQ / Privacy / Terms).
- **Fix:** add a mobile menu button + panel, or keep primary links visible.

### 3. [MEDIUM] Screenshot lightbox is off-center; keyboard inaccessible
- Zoomed image is left-aligned with a large dead gap on the right:
  measured dialog 384px wide, image 251–273px, **gapLeft 13px vs gapRight 98–120px**
  (screenshot evidence in session). Cause: `className="max-h-[78vh] w-auto …"` with no centering
  (`src/components/AppScreenshots.tsx:114`).
- **Escape does not close** the lightbox (tested): no `keydown` handler in the component.
  No scroll-lock (`body` overflow stays `visible` behind the modal), no focus trap/return.
  Close button and backdrop click do work.
- **Fix:** `mx-auto` on the image (or `flex justify-center` on dialog), add Escape handler +
  body scroll lock + focus management; use a real `<dialog>`/role.

### 4. [MEDIUM] Colour contrast failures (Lighthouse Accessibility = 96)
- Only failing audit: `color-contrast`. Failing elements include header nav links, hero
  paragraph/meta spans, and inactive showcase tab buttons — all small text in muted
  `#64748b` (`--muted` in `src/app/globals.css:9`) on light backgrounds.
- **Fix:** darken `--muted` (e.g. `#475569`-range) or increase size/weight for those texts.

### 5. [LOW] Anchor targets land underneath the sticky navbar
- No `scroll-margin-top` anywhere (checked `globals.css` + all components = 0px);
  navbar is 65px sticky. Soft-navigation anchors land with section top at `y=0`, so e.g. the
  `#widgets` showcase card top is covered by the navbar. Padded sections (pricing/features)
  mostly mask this.
- **Fix:** `section[id]{scroll-margin-top:80px}` or Tailwind `scroll-mt-20` on anchored sections.

### 6. [LOW] Route-change scroll is animated (janky), no reduced-motion support
- `html{scroll-behavior:smooth}` also applies to Next's scroll-to-top on navigation: going
  Home (scrolled 3000px) → Support left the new page at `scrollY≈333` after 1.5s (lands at 0
  eventually). No `prefers-reduced-motion` handling anywhere in `globals.css`.
- **Fix:** scope smooth scrolling to same-page anchors; add a reduced-motion media query.

### 7. [LOW] Showcase copy/logic mismatches (current `WidgetShowcase.tsx`)
- Pickleball prompt promises "one-tap Undo" (`:15`) but the UI has only **+Win / +Loss — no Undo** (verified in DOM).
- Pluralisation: hydration shows "**1 cups** to goal", countdown shows "**1 tasks** left".
- Hydration counter can read "**12 of 8 cups**" (cap is 12 at `:101`, goal is 8; bar clamps at 100% but text doesn't).
- Light/Dark toggle label shows the *current* state ("Dark Widget" while dark, `:69`) instead of the action — confusing.
- Morning Meeting "Join" is a `<span>`, not a button (fine for a mock, noted for completeness).

### 8. [LOW] Image payload / unused assets shipped
- `images.unoptimized: true` (`next.config.ts:7`) + full-size PNGs: `app-icon.png` is **976KB**
  yet rendered at 20–32px and also used as the favicon/apple-touch-icon (`layout.tsx:32-33`).
  Screenshots are 244–824KB each; `public/images/` totals 6.5MB, `out/` is 8.2MB.
- Unused files still deployed: `screen-01.png` (820KB), `screen-10.png`, `app-icon-dark.png` (1.0MB)
  — no references in `src/`.
- **Fix:** generate resized icon/favicon set (16/32/180px), compress screenshots (WebP/resize),
  delete unused images from `public/`.

### 9. [LOW] SEO gaps
- No `og:image`, no canonical URL (description/OG title present; Lighthouse SEO scored 100 regardless).

### 10. [INFO] Custom 404 depends on hosting
- Unknown URL on a plain static server returns the server's bare error page, not the app's.
  `out/404.html` (`/_not-found`) exists — verify the production host rewrites to it.

### 11. [FIXED DURING TEST] Dev server returned HTTP 500 for every page
- At test start, `npm run dev` → `GET / 500` with Next overlay screenshot:
  `Processing image failed … ./src/app/favicon.ico … The PNG is not in RGBA format!`
  (`src/app/favicon.ico` contained an RGB PNG inside the ICO; verified with `file`).
- **Fixed ~16:26 during the session** by deleting `src/app/favicon.ico` (dev now returns 200, no console errors).
- Residual: `public/favicon.ico` is the same corrupt RGB ICO (still 200/`image/x-icon` when fetched
  directly, and unused since metadata icons point elsewhere). Regenerate a valid RGBA `.ico` or drop it.

---

## Verified working

| Area | Result |
|---|---|
| Pages `/`, `/support/`, `/privacy/`, `/terms/` | All 200, correct `<title>`/H1, no console errors (dev + prod) |
| Navbar/footer links, logo, back/forward | Work (soft navigation + scroll to top) |
| Anchor links `#features #widgets #pricing #download` | All land on target (see #5 for navbar overlap) |
| Hero CTAs | Scroll correctly (see #1 for destination being wrong) |
| WidgetShowcase tabs (current: Hydration / Morning Meeting / Launch Countdown / Pickleball) | All switch + prompt text updates |
| Hydration `+1`/`Undo` | 6→7→6 cups; caps at 12, floors at 0 (older version also verified 5/8→7/8→6/8) |
| Countdown task pills | Toggle both ways, "tasks left" count correct (2→1→2) |
| Pickleball `+Win`/`+Loss` | Score + % won math correct (4:2 67% → 5:2 71% → 5:3 63%) |
| Light/Dark widget toggle | Card theme flips both ways |
| Showcase (superseded version: Weather / Remote MCP / Focus Checklist) | Tabs rendered; checklist toggled 2/3→3/3→2/3 via keyboard |
| Journey gallery (current: 3 steps) | All 3 images load; lightbox opens per step (see #3) |
| Screenshot filters (intermediate 8-screen version, since replaced) | All/Sudio/Gallery/Privacy = 8/3/2/3 correct |
| Lightbox open / Close button / backdrop click | Work (Escape: see #3) |
| Support/Privacy/Terms content + footer + mailto | Load via nav/footer; `mailto:support@aiwidgetmaker.app` present |
| Mobile layout 320/360/390px | No horizontal overflow (see note below); only nav is missing (#2) |
| OS dark mode | Dark theme renders correctly (verified by screenshot) |
| Keyboard | Buttons/links focusable & Enter-operable; checklist toggle via Enter works |
| Lighthouse (prod home) | Accessibility **96** (contrast, #4), Best Practices **100**, SEO **100** |
| `npm run build` / `npm run lint` | Both pass (Next 16.5.2, exit 0); routes `/ _not-found icon.png privacy support terms` |
| Console/network (prod) | 0 console errors; all assets 200 (one aborted RSC prefetch, benign) |

### Notes on test artefacts (not site bugs)
- Headless Chrome `--window-size=390` screenshots initially looked clipped; macOS Chrome enforces a
  ~500px minimum window, cropping the capture. True 390px iframe/DOM probes show **no overflow**.
- The in-app browser's coordinate `click` intermittently failed with
  `DOM.getNodeForLocation: No node found` even though hit-testing showed the elements visible and
  uncovered. Keyboard (Enter) clicks and DOM clicks on the same elements worked, so these were
  harness races, not site defects. Interaction results above were cross-checked both ways.

## Fixes applied (2026-12-16, follow-up)

All findings fixed **except #1 (App Store CTA destination), left as requested**.

- **Mobile nav (#2):** `Navbar` is now a client component with a ☰/✕ toggle (`md:hidden`),
  `aria-expanded`/`aria-controls`, panel closing on link click. Verified at 390px.
- **Lightbox (#3):** image centered (`mx-auto block`, measured gaps equal), Escape closes,
  body scroll-locked while open, Close auto-focused and Tab trapped, `role="dialog"` + label.
- **Contrast (#4):** light `--muted` `#64748b → #475569` (4.48:1 → 7.13:1); dark `--accent`
  `#3b82f6 → #2563eb` so white button text passes (3.68:1 → 5.17:1); new theme tokens
  `--accent-text` (light `#1d4ed8`, dark `#7db4ff`) and `--success`/`--success-soft`
  (light `#047857`, dark `#34d399`) replace `text-accent`/`text-emerald-500` text usages;
  showcase-internal blues/emerald made preview-aware. **Lighthouse Accessibility: 96 → 100**
  (Best Practices/SEO also 100; light ratios verified by calculation ≥4.6:1 on all surfaces).
- **Anchors (#5):** `[id]{scroll-margin-top:88px}` — `#pricing` lands at 88px, clear of the 65px navbar.
- **Scroll behaviour (#6):** smooth scrolling only under `prefers-reduced-motion: no-preference`;
  Navbar forces instant scroll-to-top on route change (pathname effect, hash-aware).
- **Showcase copy/logic (#7):** hydration capped at goal 8 ("8 of 8 cups", "1 cup to goal");
  countdown singular "1 task left"; pickleball gained a working **Undo** button
  (disabled until a +Win/+Loss, reverses last move); Light/Dark toggle label now shows the
  destination mode ("Dark Widget" while light).
- **Payload (#8):** valid multi-size RGBA `favicon.ico` regenerated (was corrupt RGB);
  64px/32px/180px icons generated — navbar/footer/hero now load the 5KB 64px icon instead of the
  976KB original; apple-touch uses `icon-180.png`; used screenshots downsized 1206→828px wide;
  9 unused images moved out of `public/` to `assets-unused/` (preserved, no longer deployed).
  `out/` shrank **8.2MB → 3.3MB**.
- **SEO (#9):** `og:image` and canonical (`alternates.canonical: "/"`) added to layout metadata.
- **404 (#10):** new branded `src/app/not-found.tsx` (nav/footer, Home + Support links);
  verified on dev server. Static hosts must serve `out/404.html` for unknown paths (host config).
- **Favicon (#11):** `public/favicon.ico` regenerated as valid 64/32/16 RGBA ICO; `src/app/icon.png`
  regenerated from the app icon. Dev server remains 200 with no console errors.

Verified after fixes: `npm run build` ✓, `npm run lint` ✓, Lighthouse 100/100/100,
mobile menu open/close, Escape/scroll-lock/centering, anchor landing, pickleball Undo,
pluralisation, hamburger visible at 500px (`qa-chrome/fixed-mobile-home.png`),
404 page renders (`Page not found | AI Widget Maker`).

## Reproduce
```bash
cd website
npm run dev                                   # http://localhost:3000
npm run build && python3 -m http.server 3001 --directory out   # http://localhost:3001
npm run lint
```
