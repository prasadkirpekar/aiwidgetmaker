---
name: aiwidgetmaker-create-template
description: Audit existing widget templates to avoid duplicates, brainstorm fresh template ideas for the user to pick from, generate a validated WidgetSpec template (with solid colors, contrast, and S/M/L height safety), sync it to the website (and optionally D1/iOS), rebuild, and publish live to aiwidgetmaker.app. Use whenever the user asks to create, design, brainstorm, or publish new widget templates.
---

# AI Widget Maker — Template Creation & Publishing Workflow

Follow these 7 steps **in order**. Never duplicate an existing template concept, and never deploy without passing validation and build checks.

## Step 1: Audit Current Templates (Prevent Duplicates)
Inspect the existing catalog before proposing ideas:
```bash
python3 -c "
import json
d = json.load(open('/Users/prasad/Documents/Projects/AIWidgetMaker/BackendProxy/scripts/templates_seed.json'))
items = d['templates']
print('Total:', len(items))
cats = {}
for t in items:
    cats.setdefault(t['category'], []).append((t['id'], t['title']))
for c, rows in sorted(cats.items()):
    print(f'\n=== {c} ({len(rows)}) ===')
    for tid, title in rows:
        print(f'  {tid}: {title}')
"
```
Keep the full list of existing `id`, `title`, and core mechanics in mind so every new idea is **genuinely distinct** (different use case, data mechanic, or visual layout — not just a color swap or renamed duplicate).

Note the 6 supported categories & ID prefixes:
- `Aesthetic` (`aes-*`)
- `Habits` (`hab-*`)
- `Productivity` (`pro-*`)
- `Countdowns` (`cnt-*`)
- `Finance` (`fin-*`)
- `Fun & Social` (`fun-*`)

## Step 2: Brainstorm & Pitch Fresh Ideas
If the user hasn't picked a category yet, suggest ideas across underrepresented categories (or the category they named). Optionally run `search_web` for trending iPhone widget ideas.

Present **5–8 genuinely new ideas**, each with:
- Proposed **title**, **ID** (`<prefix>-<slug>`), and **category**
- **Size (`small` / `medium` / `large`)** & **core mechanic** (e.g., `+1` counter, `Undo`, checklist, countdown, sparkline, bar chart, mini calendar, quote, dual scoreboard)
- **Visual vibe** (surface theme, accent color, font, background pattern)
- **1-line confirmation** explaining how it differs from existing templates in the same category

**Stop and ask the user to pick one or more ideas** before authoring any JSON.

## Step 3: Author the Validated `WidgetSpec` Entry
Follow the exact schema shape in [BackendProxy/scripts/templates_seed.json](file:///Users/prasad/Documents/Projects/AIWidgetMaker/BackendProxy/scripts/templates_seed.json) (use `rootNode`, `schemaVersion: 1`, `refreshPolicy`, `dataSourceBindings`, `accessorySummary`, and `initialSnapshot`):

- **No raw `{token}` placeholders:** every `{key}` referenced in text must exist in `initialSnapshot` or be a derived label.
- **Explicit gradient end color:** whenever setting `customBgHex`, also set `customBgEndHex` (same hex for solid fill, or a harmonious partner hex for gradients) so the web renderer never falls back to a mismatched dark theme end color.
- **Strong contrast:** ensure `customInkHex` has clear contrast against `customBgHex` / `customBgEndHex`.
- **Cross-family height safety (`Small`, `Medium`, `Large`):**
  - `Small`: concise KPI/ring/single headline + max 1 compact action (`<= 132pt` inner height budget)
  - `Medium`: compact spacing (`<= 6pt`), max 4 compact checklist items, tight charts/week strips
  - `Large`: full 6-row calendar / 6-item checklist / bigger rings
- **Evergreen copy:** no `"iOS 17 & 18"` or marketing `"iOS 17+"` strings inside titles, descriptions, or sample text.
- **Valid SF Symbols only:** stick to symbols supported by both SwiftUI and `BackendProxy/preview-src/widget-engine.js`.

Append the new entry to `templates` in [BackendProxy/scripts/templates_seed.json](file:///Users/prasad/Documents/Projects/AIWidgetMaker/BackendProxy/scripts/templates_seed.json) with the next sequential `sortOrder`.

*(Ask or check whether the user also wants the new template(s) pushed to Cloudflare D1 `templates_seed.sql` and bundled into iOS `SeedTemplates.swift` — keep count references in sync using `aiwidgetmaker-sync` if the total changes!)*

## Step 4: Sync Templates into `website/`
Run the sync script with Bun:
```bash
/opt/homebrew/bin/bun /Users/prasad/Documents/Projects/AIWidgetMaker/website/scripts/sync-templates.ts
```
This regenerates:
- `website/public/data/templates.json`
- `website/src/data/templatesFeatured.json`
- `website/src/data/templatesMeta.json`
- `website/src/lib/widgetEngine.{js,css}` and `widgetThemes.ts`

## Step 5: Lint, Build & Sanity-Check
Run from `/Users/prasad/Documents/Projects/AIWidgetMaker/website`:
```bash
/opt/homebrew/bin/bun run lint && /opt/homebrew/bin/bun run build
```
Verify:
- `0` ESLint errors and clean TypeScript build
- New `/gallery/<id>/index.html` static page exists in `out/gallery/<id>/`
- Optional if changing Swift renderer/bundled templates: run `xcodebuild test ... -only-testing:AIWidgetMakerTests/WidgetHeightBudgetTests`

## Step 6: Publish to DigitalOcean & Purge Cloudflare
Deploy safely (never print or echo tokens):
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
If the user asked to publish to the live app backend too, generate the `INSERT OR REPLACE` SQL for `BackendProxy/scripts/templates_seed.sql` and apply it to Cloudflare D1 `2103cddf-020e-4fb0-acd0-24a97bf74ab3` via the Cloudflare API/Wrangler.

## Step 7: Verify Live
Confirm the new template SEO page, gallery JSON, and sitemap return `HTTP 200`:
```bash
curl -s -o /dev/null -w "%{http_code}\n" "https://aiwidgetmaker.app/gallery/<id>/"
curl -s "https://aiwidgetmaker.app/data/templates.json" | grep "<id>" >/dev/null && echo "templates.json OK"
curl -s "https://aiwidgetmaker.app/sitemap.xml" | grep "<id>"
```
Report back with the live URL (`https://aiwidgetmaker.app/gallery/<id>/`), new total template count, build/lint status, and whether D1/iOS `SeedTemplates.swift` were updated or left pending.
