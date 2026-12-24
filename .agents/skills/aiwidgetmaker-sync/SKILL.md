---
name: aiwidgetmaker-sync
description: >-
  Audits and synchronizes AI Widget Maker across the iOS app, Cloudflare Worker
  backend, D1 templates, ChatGPT/Claude/Gemini plugin bundle, Next.js website,
  and App Store Connect metadata. Use when changing features, feature flags,
  schema, models, pricing/credits, templates, version numbers, or preparing a
  release for AIWidgetMaker.
---

# AI Widget Maker Cross-Surface Sync

Keeps all 6 surfaces aligned against the single codebase source of truth — preventing stale website copy, drifted MCP docs, mismatched schema versions, or outdated App Store listings.

> **Hard safety rules:**
> - **Never** archive or upload to TestFlight or submit to App Review unless explicitly asked.
> - **Never** print, echo, or commit tokens, keys, `.p8` contents, or passwords. Load credentials at runtime using the `mac-credentials` skill.
> - **Always** use `/opt/homebrew/bin/bun` for JS/TS scripts, bundling, and deploys in this repo.
> - **Always** run XCTests **signed** (no `CODE_SIGNING_ALLOWED=NO` on `xcodebuild test`, or Keychain tests fail).
> - **Always** preserve `AI`, `DB`, `keep_bindings: ["secret_text"]`, all `AI_*` plain-text env vars, `compatibility_date`, and observability `logs`+`traces` when deploying `aiwidgetmaker-api`.

---

## 1. Source of Truth Matrix

| Fact | Canonical Source | Must Match Across |
| --- | --- | --- |
| App version & build | `project.yml` (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`) | `plugin/.claude-plugin/plugin.json`, `plugin/gemini-extension.json`, `website/src/data/content.ts`, `website/src/app/changelog/page.tsx`, ASC version draft |
| Widget schema version & limits | `SharedKit/Sources/SharedKit/Models/WidgetSpecMigrator.swift` & `WidgetSpecValidator.swift` | `BackendProxy/src/validate.ts`, `BackendProxy/src/schemaManifest.ts`, `BackendProxy/src/prompts.ts`, `AIWidgetMaker/Services/AIServiceProtocol.swift`, `plugin/skills/ai-widget-maker/SKILL.md`, `README.md`, `LLD.md` |
| Feature rollout flags | `SharedKit/Sources/SharedKit/Models/FeatureFlags.swift` | `website/src/app/{features,pricing,data-sources,byok,gallery}/page.tsx`, `website/src/data/content.ts`, ASC `description` / `whatsNew` |
| Credits, IAP packs & pricing | `StoreKit` products (`app.aiwidgetmaker.credits.{300,1200,4000}`), `CreditCost`, & `BackendProxy/src/types.ts` (`STARTER_CREDITS`) | `website/src/app/{pricing,terms,privacy,page}.tsx`, `website/src/data/{content,guides}.ts`, ASC `description` / `whatsNew` / `reviewNotes` |
| Template catalog count | `BackendProxy/scripts/templates_seed.json` & D1 `templates` | `website/` (including `website/src/data/guides.ts`), `AIWidgetMaker/Views/Onboarding/OnboardingFlowView.swift`, ASC `description` / `promotionalText` |
| Assistant integrations | `BackendProxy/src/imports.ts` (`/chatgpt`, `/claude`, `/gemini`) | `plugin/{README.md,SUBMISSION_CHECKLIST.md,plugin.json,mcp.json,gemini-extension.json}`, `website/src/app/plugins/page.tsx`, `website/src/data/guides.ts`, `website/src/app/privacy/page.tsx`, `AIWidgetMaker/Views/Settings/AIProviderSettingsView.swift` |

*(Copy accuracy rule: ChatGPT = **Plugin**, Claude = **Connector**, Google Gemini = **Custom MCP / CLI** — do **not** claim Google has a public self-serve Gemini connector directory. Keep ChatGPT → Claude → Gemini ordering.)*

---

## 2. Quick Drift Audit (Run First)

Execute the read-only audit script to surface mismatches before editing:

```bash
/opt/homebrew/bin/bun /Users/prasad/Documents/Projects/AIWidgetMaker/.agents/skills/aiwidgetmaker-sync/scripts/audit_sync.ts
```

It inspects local files, live endpoints (`api.aiwidgetmaker.app`, `aiwidgetmaker.app`), and App Store Connect (`6847517404`) read-only without printing secrets.

---

## 3. Sync Workflow Checklist

Copy and track progress:

```text
Sync Progress:
- [ ] Step 1: Run scripts/audit_sync.ts and list exact drifts
- [ ] Step 2: Update SharedKit / iOS app & regenerate Xcode project if files changed (xcodegen generate)
- [ ] Step 3: Update BackendProxy (validate, schemaManifest, prompts, previewAssets, imports) & deploy Worker
- [ ] Step 4: Update plugin/ (README, SKILL.md, plugin.json, gemini-extension.json, SUBMISSION_CHECKLIST.md)
- [ ] Step 5: Update website/ (pages, content.ts, sitemap.xml, canonical URLs), build, deploy & purge CF cache
- [ ] Step 6: Update App Store Connect metadata (promoText, description, keywords, whatsNew, reviewNotes)
- [ ] Step 7: Run full verification (local Worker checks, live curl checks, signed XCTests, Debug iOS build)
```

---

## 4. Per-Surface Commands

### Backend (`BackendProxy/`)
1. If `preview-src/` changed, run:
   ```bash
   cd BackendProxy && /opt/homebrew/bin/bun run scripts/minify-preview.ts
   ```
2. Bundle Worker:
   ```bash
   cd BackendProxy && /opt/homebrew/bin/bun build src/index.ts --outfile dist/worker.min.js --target browser --format esm --minify
   ```
3. Deploy `dist/worker.min.js` via Cloudflare REST `PUT` using `CLOUDFLARE_API_TOKEN` (account `fe498648876eb9d3fbcdc13703401c08`, script `aiwidgetmaker-api`, D1 `2103cddf-020e-4fb0-acd0-24a97bf74ab3`, preserving `secret_text`, `AI`, `DB`, all `AI_*` env vars, and observability).
4. Verify live: `/health`, `/v1/schema`, `/v1/schema/manifest`, `/v1/templates`, `/mcp` (`get_widget_schema`), `/chatgpt`, `/claude`, `/gemini`.

### Website (`website/`)
1. Build static export:
   ```bash
   cd website && /opt/homebrew/bin/bun run build
   ```
2. Deploy to DigitalOcean webroot (zone `5c94f2c8acac43b056e3d4e622960f1e`, droplet `168.144.184.173`):
   ```bash
   rsync -az --delete website/out/ root@168.144.184.173:/var/www/aiwidgetmaker.app/ && ssh -o BatchMode=yes root@168.144.184.173 'chown -R www-data:www-data /var/www/aiwidgetmaker.app'
   ```
3. Purge Cloudflare zone cache (`POST /zones/5c94f2c8acac43b056e3d4e622960f1e/purge_cache` with `{"purge_everything": true}`).
4. Verify live `200` and updated strings on `/`, `/plugins/`, `/pricing/`, `/gallery/`, `/features/`, `/data-sources/`, `/privacy/`, `/terms/`, `/changelog/`, and `/sitemap.xml`.

### App Store Connect (`6847517404`)
- Authenticate via ES256 JWT using `~/.appstoreconnect/private_keys/AuthKey_P46K46W65K.p8` (Key ID `P46K46W65K`, Issuer ID `ac0c3a5e-8b65-4ac4-ad45-a6ea2d9bec0a`).
- Keep hidden `keywords` ≤ 100 chars, zero duplicate words, and **no third-party trademarks** (e.g., avoid `chatgpt`, `claude`, `gemini` inside `keywords`).
- Keep `promotionalText` ≤ 170 chars.
- Remind user of manual **App Privacy** nutrition label check in ASC UI (not exposed by REST API): `User ID` (anonymous Apple ID) and `Other User Content` (prompts / 24h temporary widget specs) → Data Not Used to Track You.

### iOS Verification
- If Swift files were added/removed, run `/opt/homebrew/bin/xcodegen generate` first.
- Run signed XCTest suite (`iPhone Air`, `638D100B-72D4-46DF-91EB-D1E10F606872`):
  ```bash
  xcodebuild test -project AIWidgetMaker.xcodeproj -scheme AIWidgetMaker -destination "id=638D100B-72D4-46DF-91EB-D1E10F606872" -only-testing:AIWidgetMakerTests
  ```
- Run Debug device build:
  ```bash
  xcodebuild build -project AIWidgetMaker.xcodeproj -scheme AIWidgetMaker -configuration Debug -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO
  ```

---

## 5. Known Pitfalls to Catch
- Website still showing `"NO CREDIT PACKS"`, `"all 8"` / `"Eight offline"`, or presenting `FeatureFlags = false` items (`healthKit`, `locationWeather`, `remoteDataSourcesAndMCP`, `customLocalLLM`) as live.
- `/privacy/` or new routes inheriting root `<link rel="canonical" href="https://aiwidgetmaker.app/">` from `website/src/app/layout.tsx` (always set `alternates: { canonical: "/<route>/" }`).
- Leftover `schemaVersion: 2` strings inside `BackendProxy/src/prompts.ts` or nested `templates_seed.json` (`t.spec.spec.schemaVersion`).
- Claiming Google offers a public Gemini connector directory.
- Forgetting to add new Worker routes (e.g. `/gemini`, `/gemini/`) on zone `aiwidgetmaker.app`.
