# AIWidgetMaker Website — Stitch v2 “Mosaic” (inventory)

Generated in Google Stitch (MCP) in the **same project** as the first pass, after the
old direction was rejected at user request (“different UI than current `/website` style”).

- **Stitch project:** `7373157363872475663` — “AIWidgetMaker Website — aiwidgetmaker.app”
- **Open:** https://stitch.withgoogle.com/projects/7373157363872475663
- **Direction chosen by user:** Widget mosaic hero (no generic two-column SaaS hero)
- **Pricing story (user-chosen):** Free + BYOK only. No credit packs, no subscriptions.
- **Scope (user-chosen):** Full sitemap incl. child/small pages, Desktop, Light + Dark.

## Design systems (new, bound to every v2 screen)

| Theme | Asset | Display name |
|---|---|---|
| Light | `assets/11518392075286402782` | AIWidgetMaker Website Mosaic Light |
| Dark | `assets/11172950114440197319` | AIWidgetMaker Website Mosaic Dark |

Tokens are unchanged from the iOS app (`htmlUI/styles.css` / LLD §9.1); only the layout
language is new.

- Light: canvas `#F7F8FA`, surface `#FFFFFF`, surface-2 `#F1F5F9`, border `#E5E7EB`,
  ink `#0F172A`, muted `#475569`, accent `#2563EB` / hover `#1D4ED8`, green `#16A34A`.
- Dark: canvas `#111318`, surface `#1C1F26`, surface-2 `#252932`, text `#F8FAFC`,
  muted `#94A3B8`, accent `#3B82F6`, green `#22C55E`.
- Locked widget surfaces (solid only, never gradients): Cobalt `#1D4ED8` white ink
  (dark widget `#172554`), Berry `#9F1239` white ink (dark `#4C0519`),
  Lime `#D9F99D` ink `#1A2E05` (dark widget `#1A2E05`, lime ink),
  Adaptive surface/text + blue ring and `+1`.
- Wallpaper gradient is allowed only as the full-bleed stage canvas
  (light `#DCE7F7→#EDF2FA→#E3EAF8`; dark `#161D2C→#11151F→#1A2232`).

## Mosaic layout language (what makes v2 different from the current site)

- Floating fully-rounded pill nav (blur pill, app-icon tile, links, blue “Get for iOS”
  pill) — not a full-width bordered header bar.
- Hero signature: full-bleed wallpaper canvas filled with real-scale overlapping iOS
  widgets (slight rotation), headline woven over the mosaic with solid colour word
  highlights, mono caption chips. No two-column hero, no centred SaaS hero.
- Body: numbered ghost chapters (01, 02…), asymmetric/sticky-label columns, full-bleed
  Cobalt/Berry/Lime/ink bands; widgets themselves are the visuals.
- Subpages (incl. Privacy/Terms/Support): slim mosaic strip under a huge headline,
  then sticky-left-label two-column prose. Legal pages are NOT centred single-column.
- Footer signature: ink `#0F172A` band, giant outlined wordmark,
  Product/Resources/Legal columns, `support@aiwidgetmaker.app`.
- Fully-rounded pill buttons/chips (min 44px), Inter/SF type, min 11px. Zero neon/glow.

## Pages — Light screens

| # | Route | Stitch screen title | Screen ID |
|---|---|---|---|
| 01 | `/` | AIWidgetMaker v2 — Home (Mosaic Light) | `e71f093caa3d4ee08bd184e83141c13d` |
| 02 | `/features` | AIWidgetMaker v2 — Features (Mosaic Light) | `0dab9b72d895430290bdc78505de27a3` |
| 03 | `/studio` | AIWidgetMaker v2 — Widget Studio (/studio) | `990fb7e5babb471597596fc8117424e9` |
| 04 | `/gallery` | AIWidgetMaker v2 — Template Gallery (Mosaic Light) | `7c7e1ee758ef4855bee1197ef3d6539f` |
| 05 | `/gallery/water-tracker` | AIWidgetMaker v2 — Water Tracker (/gallery/water-tracker) | `6c069360694b4780a0b35d21bf806b29` |
| 06 | `/pricing` | AIWidgetMaker v2 — Pricing (Mosaic Light) | `48af8055e0254a9db78197157c3d8f2e` |
| 07 | `/byok` | AIWidgetMaker v2 — BYOK (/byok) | `2d061e013ec34e52abb88c4033946352` |
| 08 | `/data-sources` | AIWidgetMaker v2 — Data Sources & Remote MCP (/data-sources) | `7f578db76d2e417eba2d1bedd3472976` |
| 09 | `/widgets` | AIWidgetMaker v2 — Widget Sizes & Home Screen Guide (/widgets) | `9d52f8fd237644e2b0d4bfc3042a0102` |
| 10 | `/download` | AIWidgetMaker v2 — Download / Get for iOS (/download) | `1f302828e8994d268512d4dcbc4ac2e6` |
| 11 | `/support` | AIWidgetMaker v2 — Support Hub (/support) | `816e0e52f2214263ad9a73a5fa7307cb` |
| 12 | `/support/faq` | AIWidgetMaker v2 — FAQ (/support/faq) | `520e047cc14a4941bfed85fb8bf90304` |
| 13 | `/contact` | AIWidgetMaker v2 — Contact (/contact) | `33c681e3d74f43a1b731a9d6df995204` |
| 14 | `/privacy` | AIWidgetMaker v2 — Privacy Policy (/privacy) | `8df39e3788f14f9f9535e10b11f6359a` |
| 15 | `/terms` | AIWidgetMaker v2 — Terms of Service (/terms) | `2576e583512e4dacb26c0405c4f36d7b` |
| 16 | `404` | AIWidgetMaker v2 — 404 Not Found | `10765a3f8d3f404cbd8b28151ae19a1c` |
| 17 | `/changelog` | AIWidgetMaker v2 — What's New (/changelog) | `31adbf7281174c6a86aa2f0ef025487b` |

Template detail (#05) is the pattern for every `/gallery/<slug>` child page; FAQ (#12)
is the pattern under Support. Routes novel vs the current Next site: `/features`,
`/studio`, `/gallery`, `/gallery/water-tracker`, `/pricing`, `/byok`, `/data-sources`,
`/widgets`, `/download`, `/support/faq`, `/contact`, `/changelog`.

## Pages — Clean Dark counterparts (COLOR_SCHEME variants, same layout/copy)

| # | Dark screen title | Screen ID |
|---|---|---|
| 01 Home | AIWidgetMaker v2 — Home (Mosaic Dark) | `96afde5e01e942f6bc6f68bf93fb9880` |
| 02 Features | AIWidgetMaker v2 — Features (Mosaic Dark) | `9f457a9d8aa840a18c1c00796659cbb7` |
| 03 Studio | AIWidgetMaker v2 — Widget Studio (Mosaic Dark) | `2f60e71d2f824dc1947fc34d9ee09b29` |
| 04 Gallery | AIWidgetMaker v2 — Template Gallery (Mosaic Dark) | `6633bef81d83439d8b50bfddd29880c7` |
| 05 Template detail | AIWidgetMaker v2 — Water Tracker (Mosaic Dark) | `9895f386e616422dbb05fe6526f551c1` |
| 06 Pricing | AIWidgetMaker v2 — Pricing (Mosaic Dark) | `ef0f35f8e99d4d1eaae6af843ea0112c` |
| 07 BYOK | AIWidgetMaker v2 — BYOK (Mosaic Dark) | `0558269341b74c41a9893baab8051c3d` |
| 08 Data/MCP | AIWidgetMaker v2 — Data Sources & Remote MCP (Mosaic Dark) | `cad37ca8ff124394ac4b5891a2470ad3` |
| 09 Sizes | AIWidgetMaker v2 — Widget Sizes & Home Screen Guide (Mosaic Dark) | `38898d4b70d94155a54fdcc1447fd087` |
| 10 Download | AIWidgetMaker v2 — Download / Get for iOS (Mosaic Dark) | `c5b61904a0d3411b9f89109a2d8dad1e` |
| 11 Support | AIWidgetMaker v2 — Support Hub (Mosaic Dark) | `420f53493db74dff85e14ebc1c04c7d7` |
| 12 FAQ | AIWidgetMaker v2 — FAQ (Mosaic Dark) | `a7798acaceeb41fda9b6b15189dc8aa5` |
| 13 Contact | AIWidgetMaker v2 — Contact (Mosaic Dark) | `b430d1261f804279a3c2985fa4df63be` |
| 14 Privacy | AIWidgetMaker v2 — Privacy Policy (Mosaic Dark) | `3d4a2a8e839e4a4387f2b5cd54e72783` |
| 15 Terms | AIWidgetMaker v2 — Terms of Service (Mosaic Dark) | `8735b99094a449258febf83789166cff` |
| 16 404 | AIWidgetMaker v2 — 404 Not Found (Mosaic Dark) | `39aa6fdd9a1d4d2ba9be13bd7298d419` |
| 17 Changelog | AIWidgetMaker v2 — What's New (Mosaic Dark) | `17878678fffb4c6e80c97affa9785783` |

## Superseded first-pass screens (same project — ignore/delete in Stitch UI)

The first 4 screens generated before the direction change (old uniform style, bound to
`assets/10984570304431687519`): Home `e6f7ee8fb18e4105a90410e9b5539429`,
Features `a0ba3b6cb48644a49fce0bab3b17bfd3`, Studio `3f4bf74a593e457aa58fec9361f7a061`,
Gallery `d0a0282ee8414bc09965b3e335c8834c`. Everything titled “v2 … (Mosaic …)” is current.

## Verification performed

- Every generation returned a screen resource (IDs above); Home Light additionally
  verified with `get_screen` + `download_file` (HTML contains mosaic headline,
  `#1D4ED8/#9F1239/#D9F99D/#2563EB/#F7F8FA`), and its Dark variant contains
  `#111318/#1C1F26/#3B82F6/#172554/#4C0519`.
- Pricing/BYOK/Privacy/FAQ HTML spot-checked: zero credit-pack prices
  (`$2.99/$9.99/$24.99`), BYOK + Keychain + support email present.
- `list_screens` on this project currently returns a sampled subset (11 entries at
  last check), so the table above is taken from generation receipts + `get_screen`,
  not from list length.

## Next step (not done here)

Implement v2 in the Next.js site (`website/src/app`) route-by-route using the maps
above: floating pill nav + ink footer as shared chrome, mosaic hero components for the
four brand widgets, sticky-label legal/support layouts. Keep the existing QA fixes
(mobile menu, contrast, lightbox a11y) when rebuilding components.
