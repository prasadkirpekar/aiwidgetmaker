# AI Widget Maker — ChatGPT Plugin, Claude Connector & Gemini MCP

Build native iPhone Home Screen widgets directly inside **ChatGPT** (Plugin), **Claude** (Connector), or **Google Gemini** (Custom Connector / CLI) using your existing subscription — zero API keys and zero extra setup required. When your widget is ready, tap the generated link to open and save it straight into the [AI Widget Maker](https://apps.apple.com/us/app/ai-widget-maker/id6847517404) iOS app.

## Remote MCP Endpoint

```
https://aiwidgetmaker.app/mcp
```

- **Protocol:** Stateless Streamable HTTP MCP
- **Auth:** None (anonymous short-lived imports, 24-hour expiry)
- **JSON Schema:** `https://api.aiwidgetmaker.app/v1/schema` (Draft 2020-12)
- **Capability Manifest:** `https://api.aiwidgetmaker.app/v1/schema/manifest`
- **Tools:**
  - `get_widget_schema` — returns the capability manifest, 5 designer layout shells (`heroMetric`, `splitRing`, `chartCard`, `checklistCard`, `countdownHero`), safe `computed` ops, spatial size profiles, curated themes, and example widgets
  - `get_widget` — loads an existing widget spec and snapshot by temporary import ID so you can edit it cleanly
  - `create_widget` — validates a widget spec, stores it temporarily for 24 hours, and returns a one-tap import link plus an `edit_token`
  - `update_widget` — refines an existing widget in place using its `id` and `edit_token`, keeping the same link

## Setup

### ChatGPT (Plugin / Connected App)
1. Open **Settings → Apps & Connectors** (or Developer Mode MCP settings).
2. Add the remote MCP server URL: `https://aiwidgetmaker.app/mcp`.
3. Ask: *"Build me a sleek emerald daily hydration widget with a ring, remaining amount left, and +250 ml / +500 ml buttons."*

### Claude (Connector — Web & Desktop)
1. Open **Settings → Connectors → Add custom connector**.
2. Paste `https://aiwidgetmaker.app/mcp` and save.
3. Ask Claude to design a widget and tap the returned link on your iPhone to import it.

### Claude Code (CLI)
```bash
claude mcp add --transport http ai-widget-maker https://aiwidgetmaker.app/mcp
```

### Google Gemini (Custom Connector — Web)
1. Open **Customization → Connected Services → + Custom**.
2. Paste `https://aiwidgetmaker.app/mcp` (Streamable HTTP) and save.
3. Ask Gemini to design a widget and tap the returned link on your iPhone to import it.

### Gemini CLI
Add to `~/.gemini/settings.json` (or install via [gemini-extension.json](gemini-extension.json)):
```json
{
  "mcpServers": {
    "ai-widget-maker": {
      "httpUrl": "https://aiwidgetmaker.app/mcp"
    }
  }
}
```

## How Importing & Editing Works

- Tapping `https://aiwidgetmaker.app/open/<id>` opens straight into AI Widget Maker via iOS Universal Links (with an interactive web preview card and custom-scheme fallback button for in-app browsers).
- Follow-up tweaks in the same chat call `update_widget` and reuse the **same** link — tapping it again updates your widget in place without creating duplicates.
- Safe `computed` expressions (`add`, `sub`, `mul`, `div`, `min`, `max`, `round`, `coalesce`, `concat`, `if`, `length`, `countWhere`) update rings, remaining totals, and status badges live on every tap.
- After importing, your widget is stored permanently on your iPhone and can be edited anytime offline or with Widget AI.
- The temporary server copy expires automatically after 24 hours.

## Privacy & Security

- This MCP server never executes downloaded code. Every widget is a strictly validated declarative layout rendered by native SwiftUI components inside the iOS app (and re-validated locally on import).
- No personal Health, Calendar, Reminders, or API key data is transmitted to this server.
- Privacy Policy: https://aiwidgetmaker.app/privacy
- Terms: https://aiwidgetmaker.app/terms

## License

MIT — see [LICENSE](LICENSE).
