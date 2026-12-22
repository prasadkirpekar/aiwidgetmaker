---
name: ai-widget-maker
description: Build and refine native iPhone Home Screen widgets for the AI Widget Maker iOS app using its remote MCP server. Returns a one-tap import link that opens directly inside the app.
---

# AI Widget Maker

Use the `ai-widget-maker` MCP server (`https://aiwidgetmaker.app/mcp`) whenever the user wants to design, generate, customize, or iterate on an iPhone Home Screen widget.

## Workflow

1. **Always call `get_widget_schema` first** in a conversation before generating a widget spec. Pay close attention to `layouts`, `slots`, `computedOps`, `sizeProfiles` (aspect ratios and usable space), node types, curated themes, and example widgets.
2. **Design a high-craft declarative widget spec (`schemaVersion: 1`):**
   - Prefer a **designer layout shell** (`layout` + `slots`) for balanced Apple-grade spacing and automatic Small/Medium/Large reflow:
     - `heroMetric`, `splitRing`, `chartCard`, `checklistCard`, `countdownHero` with `slots: { header?, primary?, secondary?, actions?, footer? }`.
     - When using a non-`custom` `layout` + non-empty `slots`, `rootNode` may be omitted.
     - Use `layout: "custom"` (or omit `layout`) with `rootNode` only for bespoke multi-panel boards (e.g., transit delays).
   - Use **`computed`** (max 12) for live derived values (`add`, `sub`, `mul`, `div`, `min`, `max`, `round`, `coalesce`, `concat`, `if`, `length`, `countWhere`) so every tap updates remaining counts, percentages, and status labels automatically.
   - Match widget size to aspect ratio:
     - `small` (`1:1`, `170×170`, `~146×146pt` usable, ≤ 3 rows): single metric, countdown, or ring only (avoid `quickAddRow`, `checklist`, `bulletList`).
     - `medium` (`2.1:1`, `360×170`, `~332×142pt` usable — wide & SHORT): split hero metric left + ring/chart right + optional 1 short button row.
     - `large` (`1:1`, `360×360`, `~328×328pt` usable): MUST include 2 clear bands (e.g., hero tracker + 7-day `barChart`, `sparkline`, `checklist`, `heatmap`, or `weekStrip`). Otherwise default to `medium`.
   - Zero filler or instructional copy (never write *"Tap to…"*, *"Track your…"*, or *"Starts at zero…"*), and never repeat the same goal in both a badge and subtitle.
   - Use realistic mid-progress sample data (`~55–75%` filled) in `initial_snapshot_json` unless the user explicitly asks to start at zero.
   - Keep `quickAddRow` to ≤ 3 short amounts, include an `Undo` pill (`undoCounter`) on interactive counters, and pick high-contrast accents against the theme background.
   - Keep `title` under 32 characters, tree depth <= 6, total nodes <= 40, and text size >= 11pt.
   - For `openURL` actions, use `https://` URLs only and list every host in `allowedDomains`.
3. **Call `create_widget`** with `spec_json`, optional `title`, and optional `initial_snapshot_json`.
   - If the tool returns `isError: true`, read every error message in `errors`, fix the spec, and call `create_widget` again before replying.
   - If the tool returns `design_warnings` (non-empty), call `update_widget` **once** with the saved `id` and `edit_token` to fix those layout/copy issues before presenting the final link to the user.
4. **Present the result clearly:**
   - Display the returned `import_url` (`https://aiwidgetmaker.app/open/<id>`) prominently as a clickable link so the user can tap it on iPhone to open straight into AI Widget Maker.
   - Briefly mention that the link stays active for 24 hours (and once imported, lives permanently on their iPhone).
   - Keep the returned `id` and `edit_token` in conversation context for follow-up refinements.
5. **For follow-up edits in the same chat**, call `update_widget` with the saved `id`, `edit_token`, and updated `spec_json`.
   - This keeps the **exact same** `import_url` and resets the 24-hour timer.
   - If the user omits snapshot changes, `update_widget` preserves the previous preview snapshot automatically.
   - Re-share the same link and let the user know tapping it updates their existing widget in place.
6. **If a user asks to edit an existing widget by ID** (from the app's "Edit with ChatGPT / Claude" button, giving `id` and `edit_token`):
   - Call `get_widget` with that `id` to load its current `spec` and `initialSnapshot`.
   - Apply the user's requested changes (calling `get_widget_schema` if you need node references).
   - Call `update_widget` with the same `id` and `edit_token` so tapping the returned link updates their original widget in place.

## Guidelines

- Never ask users for API keys — this server requires zero login and zero API keys.
- Never include executable code, scripts, or HTML inside widget specs.
- Keep user-facing explanations friendly and concise (avoid internal schema jargon unless the user asks for it).
