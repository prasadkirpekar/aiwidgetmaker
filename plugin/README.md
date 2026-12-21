# AI Widget Maker — Remote MCP Plugin

Build native iPhone Home Screen widgets directly inside **ChatGPT** or **Claude** using your existing subscription — zero API keys and zero extra setup required. When your widget is ready, tap the generated link to open and save it straight into the [AI Widget Maker](https://apps.apple.com/us/app/ai-widget-maker/id6847517404) iOS app.

## Remote MCP Endpoint

```
https://aiwidgetmaker.app/mcp
```

- **Protocol:** Stateless Streamable HTTP MCP
- **Auth:** None (anonymous short-lived imports, 24-hour expiry)
- **Tools:**
  - `get_widget_schema` — returns declarative widget rules, spatial size profiles, curated themes, and example widgets
  - `get_widget` — loads an existing widget spec and snapshot by temporary import ID so you can edit it cleanly
  - `create_widget` — validates a widget spec, stores it temporarily for 24 hours, and returns a one-tap import link plus an `edit_token`
  - `update_widget` — refines an existing widget in place using its `id` and `edit_token`, keeping the same link

## Setup

### Claude (Web & Desktop)
1. Open **Settings → Connectors → Add custom connector**.
2. Paste `https://aiwidgetmaker.app/mcp` and save.
3. Ask: *"Build me a sleek obsidian coffee & hydration tracker widget for my iPhone Home Screen."*

### Claude Code (CLI)
```bash
claude mcp add --transport http ai-widget-maker https://aiwidgetmaker.app/mcp
```

### ChatGPT
1. Open **Settings → Apps & Connectors** (or Developer Mode MCP settings).
2. Add the remote MCP server URL: `https://aiwidgetmaker.app/mcp`.
3. Ask ChatGPT to design a widget and tap the returned link on your iPhone to import it.

## How Importing & Editing Works

- Tapping `https://aiwidgetmaker.app/open/<id>` opens straight into AI Widget Maker via iOS Universal Links (with a web preview card and custom-scheme fallback button for in-app browsers).
- Follow-up tweaks in the same chat call `update_widget` and reuse the **same** link — tapping it again updates your widget in place without creating duplicates.
- After importing, your widget is stored permanently on your iPhone and can be edited anytime offline or with Widget AI.
- The temporary server copy expires automatically after 24 hours.

## Privacy & Security

- This MCP server never executes downloaded code. Every widget is a strictly validated declarative layout rendered by native SwiftUI components inside the iOS app (and re-validated locally on import).
- No personal Health, Calendar, Reminders, or API key data is transmitted to this server.
- Privacy Policy: https://aiwidgetmaker.app/privacy
- Terms: https://aiwidgetmaker.app/terms

## License

MIT — see [LICENSE](LICENSE).
