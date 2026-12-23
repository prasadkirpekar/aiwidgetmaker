# Directory Submission Checklist — ChatGPT Plugins, Claude Connectors & Gemini (v1.2)

Published at `https://github.com/prasadkirpekar/aiwidgetmaker-plugin` (v1.2 is live on the App Store, ready for end-to-end reviewer testing).

---

## Live Endpoint Verification

- **MCP URL:** `https://aiwidgetmaker.app/mcp`
- **JSON Schema:** `https://api.aiwidgetmaker.app/v1/schema`
- **Capability Manifest:** `https://api.aiwidgetmaker.app/v1/schema/manifest`
- **Smart Redirects:** `https://aiwidgetmaker.app/chatgpt` · `/claude` · `/gemini`
- **AASA:** `https://aiwidgetmaker.app/.well-known/apple-app-site-association`
- **OpenAI Verification URL:** `https://aiwidgetmaker.app/.well-known/openai-apps-challenge`
- **Web Fallback Card:** `https://aiwidgetmaker.app/open/<id>`
- **Import JSON API:** `https://api.aiwidgetmaker.app/v1/imports/<id>`
- **Privacy Policy:** `https://aiwidgetmaker.app/privacy`
- **App Store:** `https://apps.apple.com/us/app/ai-widget-maker/id6847517404`

---

## Listing Copy (Shared)

- **Name:** `AI Widget Maker`
- **Short description (<= 100 chars):** `Design custom iPhone Home Screen widgets and open them straight into AI Widget Maker.`
- **Long description:**
  > Turn plain-English ideas into polished, native iPhone Home Screen widgets right inside chat. AI Widget Maker validates your widget layout, returns a one-tap link that opens directly in the iOS app, and lets you iterate on the same widget until it looks just right — with zero API keys or logins required. Imported widgets live permanently on your device, while temporary share links expire automatically after 24 hours.
- **Icons needed:** Square PNG (`512x512` and `1024x1024`) in both Light and Dark variants (export from iOS AppIcon asset).
- **Support URL / Email:** `https://aiwidgetmaker.app` / `support@aiwidgetmaker.app`

---

## Tool Annotation Justifications

| Tool | `readOnlyHint` | `destructiveHint` | `openWorldHint` | Reason |
| --- | :---: | :---: | :---: | --- |
| `get_widget_schema` | `true` | `false` | `false` | Pure static documentation/schema read; no mutations or external calls. |
| `get_widget` | `true` | `false` | `false` | Reads a temporary 24h widget import by ID so the assistant can edit an existing widget. |
| `create_widget` | `false` | `false` | `false` | Creates a new anonymous 24h temporary widget import in D1; never deletes or alters existing user data. |
| `update_widget` | `false` | `true` | `false` | Overwrites the caller's existing temporary widget import in place (no version history) when matching SHA-256 `edit_token` is supplied. |

---

## 1. OpenAI ChatGPT Plugin Directory (`platform.openai.com`)

- [ ] Create app/plugin listing pointing at `https://aiwidgetmaker.app/mcp`.
- [ ] Copy the domain verification token OpenAI issues and add it as a **plain_text** env var named `OPENAI_APPS_CHALLENGE` on Cloudflare Worker `aiwidgetmaker-api`.
- [ ] Verify `curl https://aiwidgetmaker.app/.well-known/openai-apps-challenge` returns HTTP `200` with the exact token.
- [x] Demo video ready: `https://drive.google.com/file/d/1X4lJAxKhlzq7XvaV8E6lFAQWgjJSmDCQ/view?usp=drivesdk`
- [ ] Upload Light & Dark square icons, short/long descriptions, privacy/terms URLs, and the demo video above.
- [ ] Confirm no monetization/upsells appear in MCP responses (all credit purchases stay strictly inside the iOS app).
- [ ] Submit (note: OpenAI allows one active review at a time), then set `CHATGPT_PLUGIN_URL` env var on Worker `aiwidgetmaker-api`.

## 2. Anthropic Claude Connectors Directory (`claude.ai/directory/manage`)

- [ ] Signed in with a paid Claude account.
- [ ] Push `plugin/` to a public GitHub repo (no reserved words: `claude`, `anthropic`, `official`).
- [ ] Confirm `README.md` >= 40 words, `LICENSE`, `.claude-plugin/plugin.json`, `.mcp.json`, and `skills/ai-widget-maker/SKILL.md` are at the repo root.
- [ ] Submit either the **Remote MCP connector** (`https://aiwidgetmaker.app/mcp`) and/or the **Plugin repository URL**.
- [ ] Auth setting: **None** (anonymous short-lived imports).
- [ ] Paste **Reviewer Test Notes** below, then set `CLAUDE_PLUGIN_URL` env var on Worker `aiwidgetmaker-api`.

## 3. Google Gemini (Manual Custom MCP & Gemini CLI — No Public Directory)

> Google does **not** currently offer a public, self-serve Gemini connector directory for third-party consumer apps. Skip directory submission here and support manual/developer setup instead:

- [ ] Verify `https://aiwidgetmaker.app/mcp` works via Streamable HTTP in **Gemini Enterprise** (Custom MCP Data Store) or **Gemini CLI**.
- [ ] Verify `gemini-extension.json` works cleanly in Gemini CLI (`gemini extensions install https://github.com/prasadkirpekar/aiwidgetmaker-plugin`).
- [ ] Optional: keep `https://aiwidgetmaker.app/gemini` as the copy-URL setup guide (only set `GEMINI_PLUGIN_URL` if Google launches a public listing later).

---

## Reviewer Test Notes & Demo Script

1. Ask: *"Create a sleek obsidian daily hydration tracker widget with a progress bar and +1 button for my iPhone."*
2. Confirm the assistant calls `get_widget_schema`, then `create_widget`, and returns a link `https://aiwidgetmaker.app/open/<id>`.
3. Ask: *"Change the theme to teal and rename it Hydration Pro."*
4. Confirm the assistant calls `update_widget` with the saved `id` + `edit_token` and returns the **same** link URL.
5. Open the link on an iPhone with AI Widget Maker installed (or test the web preview card on desktop): confirm the themed preview card renders with **"Open in AI Widget Maker"**, **"Copy Widget Link"**, and App Store download link, and tapping into the app opens the widget straight in Studio preview.
