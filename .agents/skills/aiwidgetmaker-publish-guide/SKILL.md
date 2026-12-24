---
name: aiwidgetmaker-publish-guide
description: Research, draft, validate, and publish a new SEO guide on aiwidgetmaker.app using one of the 5 structured Guide formats, live embedded widget templates, and automated DigitalOcean + Cloudflare deployment. Use whenever the user asks to write, research, create, or publish a new guide or blog article for AI Widget Maker.
---

# AI Widget Maker — Guide Publishing Workflow

Follow these 6 steps **in order**. Do not skip confirmation gates or invent template IDs.

## Step 1: Ask Which Format to Publish & Prevent Cannibalization
Read [website/src/data/guides.ts](file:///Users/prasad/Documents/Projects/AIWidgetMaker/website/src/data/guides.ts) first to see existing slugs, intents, and current schema types.

- **No keyword cannibalization:** If an existing guide already targets the same search intent (e.g., GSC shows impressions on an existing URL for a phrasing tweak), **upgrade that existing URL** instead of creating a competing duplicate slug. Only create a new slug when the search intent is genuinely distinct (e.g., `comparison` vs `showcase` vs `how-to`).
- **Single-topic focus:** Keep assistant-specific articles focused on that one assistant (e.g., keep a ChatGPT guide focused on ChatGPT; don't mix unrelated Claude/Gemini setup boilerplate into it).

Ask the user which of the **5 defined `GuideFormat` templates** they want (using `ask_question` or plain text if they already named one):
- `how-to` (**How-To Guide**) — step-by-step walkthrough (`steps`, `callout`, `widget`)
- `comparison` (**Comparison**) — head-to-head breakdown (`verdict`, `table` with `rowHeader`, `widget`)
- `showcase` (**Showcase**) — curated gallery of live widget ideas (`widgetGrid`, `widget`)
- `cookbook` (**Prompt Cookbook**) — copy-ready AI widget prompts paired with live previews (`prompts`)
- `playbook` (**Playbook**) — practical explainer / troubleshooting guide (`callout`, `table`, `bullets`, `prose`)

## Step 2: Research the Web & Propose Ideas
Run targeted web searches (`search_web`) around the chosen format, focusing on high-intent queries for **AI widget maker**, **custom iPhone widgets**, **interactive Home Screen / Lock Screen widgets**, **ChatGPT/Claude widget workflows**, and current user pain points.

Present **4–5 concrete article ideas**, each with:
- Proposed **title** & URL **slug**
- Target **search intent / keyword angle**
- Why it stands out (what live widget templates from our catalog make it interactive)
- Brief 1-line outline

**Stop and ask the user to confirm one topic** (and any angle/keyword tweaks) before writing.

## Step 3: Pick Real Template IDs & Ground Facts
Before drafting:
- Check real template IDs in [website/public/data/templates.json](file:///Users/prasad/Documents/Projects/AIWidgetMaker/website/public/data/templates.json) so every `templateId` in `widget`, `widgetGrid`, or `prompts` blocks exists and renders cleanly.
- Cross-check any product claims against the actual repo & live app:
  - Template count is **142 live templates**
  - Starter credits: **`9` free starter credits** (`STARTER_CREDITS = 9` in `BackendProxy/src/types.ts`; `3` credits per new build, `1` credit per edit), optional non-expiring packs (`$1.99` / `$4.99` / `$9.99`), zero subscriptions, BYOK (`$0` app fee)
  - Naming: **ChatGPT (Plugin)**, **Claude (Connector)**, **Gemini (Custom MCP)** — never claim Google offers a public Gemini connector directory
  - **Single source of truth for MCP setup:** Never repeat click-by-click ChatGPT/Claude/Gemini Settings steps inside articles. Link directly to the dedicated setup pages (`https://aiwidgetmaker.app/chatgpt`, `https://aiwidgetmaker.app/claude`, `https://aiwidgetmaker.app/gemini`, or `/plugins/`) using a `callout` block's `ctaHref` + `ctaLabel` button alongside `copyValue: "https://aiwidgetmaker.app/mcp"`
  - Evergreen OS wording: prefer **iPhone**, **iPhone & iPad**, or **Native iOS** (avoid `"iOS 17 & 18"` or marketing `"iOS 17+"`)
  - AI prompts work **in any language** (avoid saying "plain English only")

## Step 4: Write & Append the Guide
Add the new `Guide` entry to the `GUIDES` array in [website/src/data/guides.ts](file:///Users/prasad/Documents/Projects/AIWidgetMaker/website/src/data/guides.ts), matching the exact TypeScript interface:
- `slug`, `format`, `title`, `shortTitle`, `description`, `kicker`, `readTime`, `updated` (`YYYY-MM-DD`)
- `tldr`: concise summary + `meta` chips (2–4 short items)
- `verdict` (include for `comparison` format)
- `sections`: semantic `id`, `heading`, and rich `blocks` (`prose`, `steps`, `callout` with optional `copyValue`/`copyLabel` and clickable `ctaHref`/`ctaLabel` pill button, `table` with `rowHeader`, `widget`, `widgetGrid`, `prompts`, `bullets`)
- `faqs`: **always include** 3–5 concise Q&As (powers `FAQPage` JSON-LD rich results automatically)
- `relatedLinks`: 3–4 internal links (cross-link sibling guides + dedicated `/chatgpt`, `/claude`, `/plugins/`, `/gallery/`, or `/download/` pages)

The Next.js static site automatically generates:
- `/guides/<slug>/` with TOC, live `WidgetSpecCard` embeds, copy buttons, FAQs, and JSON-LD (`Article`, `FAQPage`, `BreadcrumbList`)
- Updated `/guides/` index and `/sitemap.xml`

## Step 5: Lint & Build
Run from `/Users/prasad/Documents/Projects/AIWidgetMaker/website` using Bun:
```bash
/opt/homebrew/bin/bun run lint && /opt/homebrew/bin/bun run build
```
Confirm **0 lint errors** and the new `/guides/<slug>` path appears in the static export output (`out/guides/<slug>/index.html`). Fix any TypeScript, ESLint, or missing-template errors before deploying.

## Step 6: Deploy to DigitalOcean & Verify Live
1. Load credentials safely from `~/.zshrc` (never print or echo tokens):
```bash
zsh -c '
set -e
source ~/.zshrc >/dev/null 2>&1
rsync -az --delete /Users/prasad/Documents/Projects/AIWidgetMaker/website/out/ root@168.144.184.173:/var/www/aiwidgetmaker.app/
ssh root@168.144.184.173 "chown -R www-data:www-data /var/www/aiwidgetmaker.app"
TOKEN="${CLOUDFLARE_API_TOKEN:-$CLOUDFLARE_TOKEN}"
if [ -n "$TOKEN" ]; then
  CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST \
    "https://api.cloudflare.com/client/v4/zones/5c94f2c8acac43b056e3d4e622960f1e/purge_cache" \
    -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" \
    --data "{\"purge_everything\":true}")
  echo "CF purge HTTP: $CODE"
fi
'
```
2. Verify the new page and sitemap return `HTTP 200`:
```bash
curl -s -o /dev/null -w "%{http_code}\n" "https://aiwidgetmaker.app/guides/<slug>/"
curl -s "https://aiwidgetmaker.app/sitemap.xml" | grep "<slug>"
```
3. Report back with the live URL, guide format, embedded template IDs, build/lint status, and deploy/purge HTTP codes.
