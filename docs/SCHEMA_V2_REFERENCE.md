# Widget Engine v2 Schema Reference (`format: 2`)

> **Latest schema only.** This document specifies the canonical **Widget Engine v2 (`format: 2`)** JSON format, every property constraint, valid JSON examples, and exact compiler, runtime, and renderer mechanics as implemented in `BackendProxy/src/engine/` and `SharedKit/Sources/SharedKit/`.

---

## Table of Contents

1. [Top-Level `Spec` Object & Reactive Data Model](#1-top-level-spec-object--reactive-data-model)
2. [`style` & Visual Token System](#2-style--visual-token-system)
3. [`state[]` — Typed State Declarations (All 8 Kinds)](#3-state--typed-state-declarations-all-8-kinds)
4. [`derived[]`, Expressions (`Expr`) & `{key}` Interpolation](#4-derived-expressions-expr--key-interpolation)
5. [`sources[]` — Live Data Sources & Built-In Manifests](#5-sources--live-data-sources--built-in-manifests)
6. [`layout` — Shells (6), Slots (5) & Responsive Sizing](#6-layout--shells-6-slots-5--responsive-sizing)
7. [UI AST Nodes — Complete Reference (All 36 Nodes)](#7-ui-ast-nodes--complete-reference-all-36-nodes)
8. [Interactive Actions (All 13 Types) & Undo Mechanics](#8-interactive-actions-all-13-types--undo-mechanics)
9. [`accessory` — iOS Lock Screen Summary](#9-accessory--ios-lock-screen-summary)
10. [Compiler Normalization & Validation Quick Reference](#10-compiler-normalization--validation-quick-reference)

---

## 1. Top-Level `Spec` Object & Reactive Data Model

A Widget Engine v2 spec is a purely declarative, fail-closed JSON object. All data lives in typed `state[]` declarations; `derived[]` computes reactive values from `state[]` (and other `derived[]` keys); UI nodes read those keys through `{key}` interpolation or direct key properties; and interactive `actions` mutate `state[]` with automatic undo history.

```mermaid
flowchart LR
  SRC["sources[] (live data)"] -->|"state[].from"| ST["state[] (typed values)"]
  ST --> DRV["derived[] (acyclic Expr)"]
  ST --> READ["{key} placeholders & when.condition"]
  DRV --> READ
  READ --> UI["layout.slots (36 UI nodes)"]
  UI -->|"user tap"| ACT["actions (13 types)"]
  ACT -->|"mutate + push undo[<=20]"| ST
```

### `Spec` Properties

| Property | Required | Type / Constraint | How the Engine Handles It |
| --- | --- | --- | --- |
| `format` | Yes | Literal `2` | Identifies Widget Engine v2. `cleanupSpecObject` coerces string `"2"` to integer `2`. |
| `id` | No | `string` matching `^[a-z][a-z0-9-]{2,47}$` | Optional on input. Compiler assigns `w-<8 hex>` when missing on build; in edit mode with a base spec, pins `id` back to the base spec's `id` and emits an `id_pinned` warning if changed. |
| `title` | Yes | `string` (1..32 chars) | Trimmed during cleanup. Used as the widget display title in pickers and metadata. |
| `family` | Yes | `"small" \| "medium" \| "large"` | Target size hint used for compiler height budgets and family-specific layout rules. In edit mode, pinned to base spec's family unless the prompt explicitly requests a resize. |
| `style` | Yes | `Style` | Visual theme, gradient, accent, font, custom hex palette, border, pattern, and type scale. |
| `state` | Yes | `StateDecl[]` (max **24**) | Typed state declarations. All keys must match `^[a-zA-Z][a-zA-Z0-9_]{0,31}$` and be unique across `state[]` and `derived[]` combined. |
| `derived` | No | `DerivedDecl[]` (max **12**) | Acyclic computed expressions evaluated in topological dependency order on every render. |
| `sources` | No | `SourceDecl[]` (max **4**) | Optional live data sources. Omit or pass `[]` for purely local/manual widgets. |
| `layout` | Yes | `Layout` (`{ shell, slots }`) | Discriminated union on `shell`. Controls slot placement and free-form nesting. |
| `accessory` | No | `Accessory` | Optional iOS Lock Screen summary (ignored on Android). |

**Size & Identifier Limits:** `KEY_PATTERN = ^[a-zA-Z][a-zA-Z0-9_]{0,31}$` · `HEX_COLOR_PATTERN = ^#[0-9A-Fa-f]{6}$` · `SPEC_ID_PATTERN = ^[a-z][a-z0-9-]{2,47}$` · `MAX_SPEC_BYTES = 24,000` · `MAX_SNAPSHOT_BYTES = 16,000`.

### Model Wrapper Envelope (AI Output) vs Bare `Spec`

The parser accepts **either** a bare `Spec` object (`{ "format": 2, ... }`) **or** the AI output wrapper envelope below:

```json
{
  "designBrief": {
    "palette": "Emerald-to-teal vertical gradient with mint accent and white ink",
    "voice": "rounded",
    "hero": "1250 ml metric paired with an 82pt mint progress ring",
    "interaction": "Quick-add +250/+500 ml with Undo pill"
  },
  "notice": null,
  "spec": {
    "format": 2,
    "title": "Daily Hydration",
    "family": "medium",
    "style": { "theme": "emerald", "accent": "mint", "font": "rounded" },
    "state": [{ "key": "ml", "type": "number", "initial": 1250, "min": 0, "max": 4000 }],
    "layout": {
      "shell": "heroMetric",
      "slots": {
        "primary": { "type": "text", "content": "{ml} ml", "style": "metric" },
        "actions": { "type": "quickAddRow", "value": "ml", "amounts": [250, 500], "unit": "ml" }
      }
    }
  }
}
```

- `designBrief` (`{ palette <=200c, voice <=120c, hero <=200c, interaction <=200c }`) is optional metadata validated only when present; stripped if accidentally nested inside `spec`.
- `notice` (`string <=240c | null`) surfaces an honest user-facing note when requested live data isn't connected; `null` otherwise.

---

## 2. `style` & Visual Token System

| Property | Required | Type / Values | Engine Behavior |
| --- | --- | --- | --- |
| `theme` | Yes | 12 `ThemeToken` values | Base canvas palette and default ink/surface polarity. |
| `gradientTo` | No | `ThemeToken` | Optional secondary theme blended with `theme`. Ignored when `custom.bgEnd` is set. |
| `gradientDirection` | No | `"vertical" \| "diagonal" \| "horizontal" \| "radial"` | Defaults to `"diagonal"` on iOS. `radial` anchors at `topLeading` (`startRadius: 8..10`, `endRadius: 240..260`). |
| `accent` | No | `ColorValue` (17 tokens OR `#RRGGBB`) | Default tint for rings, charts, buttons, glow borders, and chips when a node omits its own `color`. |
| `font` | No | `FontToken` (11 values) | Semantic typography token (also overridable per `text` node). Defaults to `"system"`. |
| `custom` | No | `{ bg?, bgEnd?, bgStops?, bgAngle?, ink?, accent? }` | Optional `#RRGGBB` hex overrides, 2–4 stop gradient (`bgStops`), custom angle (`bgAngle` 0..360), and hex `accent`. Compiler auto-prepends `#` to bare 6-digit hex strings. |
| `border` | No | `"none" \| "thin" \| "bold" \| "inset" \| "glow"` | Outer border decoration. When omitted or `"none"` (and not tinted), iOS adds a subtle `0.8pt` diagonal specular rim stroke automatically. |
| `pattern` | No | `"none" \| "dots" \| "grid" \| "stripes"` | Procedural `Canvas` overlay rendered in `colors.ink` at `8%` opacity. Disabled in widget tinted/accented rendering mode. |
| `typeScale` | No | `"normal" \| "large"` | `"large"` multiplies body/UI fonts by `1.08×`, multiplies `headline` and `metric` by `1.24×`, and tightens non-large `vStack` spacing by `0.82×`. |

### `theme` Tokens (12)

| Token | Primary Hex | End Hex | Default Ink | Canvas Polarity |
| --- | --- | --- | --- | --- |
| `adaptive` | `#1e293b` | `#0f172a` | `#f8fafc` | Follows system Light/Dark on iOS |
| `obsidian` | `#09090b` | `#18181b` | `#f4f4f5` | Dark |
| `slate` | `#334155` | `#0f172a` | `#f8fafc` | Dark |
| `cream` | `#fef3c7` | `#fde68a` | `#1c1917` | **Light** |
| `cobalt` | `#1d4ed8` | `#4c1d95` | `#ffffff` | Dark |
| `berry` | `#9f1239` | `#4c1d95` | `#ffffff` | Dark |
| `lime` | `#d9f99d` | `#bef264` | `#1a2e05` | **Light** |
| `teal` | `#0f766e` | `#134e4a` | `#f0fdfa` | Dark |
| `sky` | `#0284c7` | `#0369a1` | `#f0f9ff` | Dark |
| `amber` | `#d97706` | `#92400e` | `#fffbeb` | Dark |
| `plum` | `#6b21a8` | `#3b0764` | `#faf5ff` | Dark |
| `emerald` | `#059669` | `#064e3b` | `#ecfdf5` | Dark |

**Custom hex luminance rule:** When `custom.bg` is supplied, iOS computes perceptual luminance `0.299*R + 0.587*G + 0.114*B` (normalized `0..1`). Values `> 0.55` set `isLightCanvas = true`, flipping muted opacity and frosted surface overlays automatically.

### `color` Tokens (17)

`ink`, `muted`, `accent`, `blue`, `indigo`, `purple`, `pink`, `coral`, `red`, `orange`, `amber`, `yellow`, `lime`, `green`, `mint`, `teal`, `cyan`.

- `ink` resolves to `colors.ink` (theme foreground or `custom.ink`).
- `muted` resolves to `colors.ink` at `64%` opacity (light canvas) or `72%` opacity (dark canvas).
- `accent` delegates to `style.accent` (passing through contrast protection below).

### Contrast Protection (Compiler Warnings + iOS Runtime Remapping)

| Theme | Compiler `low_contrast` Warning (`style.accent`) | iOS Runtime `safeToken()` Automatic Remap |
| --- | --- | --- |
| `amber` | `orange`, `yellow`, `amber` | `amber`, `orange`, `yellow`, `coral` → `ink` |
| `emerald` | `green`, `teal`, `cyan` | `green`, `teal`, `cyan` → `mint` |
| `teal` | `cyan` | `teal`, `green` → `mint`; `cyan` → `ink` |
| `sky` | `blue`, `cyan` | `blue`, `cyan` → `ink` |
| `cobalt` | `blue`, `indigo` | `blue`, `indigo` → `cyan` |
| `berry` | `pink`, `red` | `red`, `pink`, `coral` → `amber` |
| `plum` | — | `purple` → `pink` |
| `lime` | `yellow`, `lime` | On light canvas: `lime`, `yellow` → `green` |

`safeToken()` is bypassed whenever `custom.bg` is set or WidgetKit renders in accented/tinted mode.

### `font` Tokens (11, from `shared/fonts.json`)

| Token | iOS Font | Android Font | Web Font Stack | Bundled |
| --- | --- | --- | --- | --- |
| `system` | system | Roboto | system-ui, -apple-system, ... | No |
| `rounded` | rounded | Nunito | Nunito, ui-rounded, SF Pro Rounded | Yes |
| `serif` | serif | Noto Serif | Noto Serif, ui-serif, New York, Georgia | No |
| `mono` | monospaced | Roboto Mono | Roboto Mono, ui-monospace, SF Mono, Menlo | No |
| `geometric` | Futura | Jost | Jost, Futura, Century Gothic | Yes |
| `humanist` | Avenir Next | Nunito Sans | Nunito Sans, Avenir Next, Avenir | Yes |
| `grotesk` | Helvetica Neue | Inter | Inter, Helvetica Neue, Helvetica, Arial | Yes |
| `editorial` | Georgia | Merriweather | Merriweather, Georgia, Cambria | Yes |
| `typewriter` | American Typewriter | Courier Prime | Courier Prime, American Typewriter, Courier New | Yes |
| `engraved` | Copperplate | Cinzel | Cinzel, Copperplate, Georgia | Yes |
| `elegant` | Optima | Marcellus | Marcellus, Optima, Palatino Linotype | Yes |

### `border` Details (iOS)

- `none`: no explicit border (renders automatic `0.8pt` specular rim stroke when untinted).
- `thin`: `1.2pt` stroke at `22%` ink opacity.
- `bold`: `3.0pt` stroke at `55%` ink opacity.
- `inset`: inner rounded rect inset `5pt` (`cornerRadius - 5`, min `8`), `1.2pt` stroke at `28%` ink opacity.
- `glow`: `2.2pt` accent stroke at `75%` opacity with `8pt` shadow radius at `55%` accent opacity.

### `pattern` Details (iOS)

- `dots`: `2.2pt` circles spaced every `14pt`.
- `grid`: `0.7pt` orthogonal lines spaced every `18pt`.
- `stripes`: `1.1pt` diagonal lines spaced every `14pt`.

### `style` Example

```json
{
  "theme": "obsidian",
  "gradientDirection": "radial",
  "accent": "amber",
  "font": "geometric",
  "custom": { "bg": "#111827", "bgEnd": "#312E81", "ink": "#F9FAFB" },
  "border": "glow",
  "pattern": "grid",
  "typeScale": "large"
}
```

---

## 3. `state[]` — Typed State Declarations (All 8 Kinds)

Every entry in `state[]` (max **24**) shares three required properties and one optional live binding:

| Common Field | Required | Description |
| --- | --- | --- |
| `key` | Yes | Unique identifier matching `^[a-zA-Z][a-zA-Z0-9_]{0,31}$` (unique across `state` and `derived`). |
| `type` | Yes | Discriminator: `number \| text \| flag \| choice \| date \| list \| series \| checklist`. |
| `initial` | Yes | Default/preview value matching the declared `type`. |
| `from` | No | `{ "source": "<sourceId>", "field": "<manifestField>" }`. Populated on live data refresh. |

### 1. `number`

- **Extra fields:** `min?: number` (finite), `max?: number` (finite). Compiler enforces `max > min` when both are specified.
- **Engine behavior:** `increment` clamps to `[min, max]` by default, or wraps (`> max` → `min`, `< min` → `max`) when `wrap: true`. Formatted via `formatRuntimeNumber()` (integers without decimals; non-integers rounded to 2 decimal places with trailing zeros stripped; `-0` normalized to `0`).

```json
{ "key": "ml", "type": "number", "initial": 1250, "min": 0, "max": 4000 }
```

### 2. `text`

- **Constraint:** `initial` is a string up to **200** characters. Trimmed during cleanup.
- **Engine behavior:** Used for labels, conditions, dynamic HTTPS URLs (`openURL`/`image`), and QR payloads. Note: if a `text` string matches an ISO-8601 date regex, `{key}` interpolation automatically formats it as `"Mon D"`.

```json
{ "key": "condition", "type": "text", "initial": "Partly Cloudy", "from": { "source": "wx", "field": "condition" } }
```

### 3. `flag`

- **Constraint:** `initial` must be boolean (`true` or `false`).
- **Engine behavior:** Bound by `toggleButton`, `toggleFlag`, `if`, `when.condition`, and boolean ops (`and`, `or`, `not`). Inside `{key}` interpolation it displays as `"On"` / `"Off"`; inside `concat` it stringifies as `"true"` / `"false"`.

```json
{ "key": "isLive", "type": "flag", "initial": false }
```

### 4. `choice`

- **Extra fields:** `options: string[]` (**2..6** unique strings, each **1..20** chars).
- **Constraint:** `initial` must match an entry in `options`.
- **Engine behavior:** Bound by `statePicker`, `cycle`, and `set`. Compiler rejects `set` actions targeting a value outside `options`.

```json
{ "key": "round", "type": "choice", "options": ["Q1", "Q2", "Q3", "Q4"], "initial": "Q1" }
```

### 5. `date`

- **Constraint:** `initial` is an ISO-8601 string or `null`.
- **Engine behavior:** Both TS and Swift parse full ISO timestamps (with or without fractional seconds), `YYYY-MM-DD`, and `YYYY-MM-DD HH:mm:ss`. `{key}` displays dates as `"Mon D"` in **UTC** (or `"—"` when `null`).

```json
{ "key": "tripDate", "type": "date", "initial": "2027-02-05" }
```

### 6. `list`

- **Constraint:** `initial` is `string[]` (max **20** items, each `<= 120` chars). Empty `[]` is allowed.
- **Engine behavior:** Used by `bulletList` and `barChart.labels`. `{key}` interpolation joins items with `", "`.

```json
{ "key": "labels", "type": "list", "initial": ["M", "T", "W", "T", "F", "S", "S"] }
```

### 7. `series`

- **Constraint:** `initial` is `number[]` (max **60** finite numbers). Empty `[]` is currently schema-valid.
- **Engine behavior:** Used by `barChart`, `sparkline`, `heatmap`, and `highlightedDays` on `weekStrip`/`miniCalendar`. On iOS, if a key resolves to a `checklist`, `seriesValue()` can coerce entries to `1.0`/`0.0`.

```json
{ "key": "weekly", "type": "series", "initial": [3, 5, 4, 6, 8, 5, 7] }
```

### 8. `checklist`

- **Constraint:** `initial` is **1..12** objects `{ label: string (1..40 chars), done: boolean }`. Bare strings or booleans are rejected.
- **Engine behavior:** Bound by `checklist`, `toggleItem`, and `countDone`. `{key}` interpolation formats as `"done/total"` (e.g., `"2/4"`).

```json
{
  "key": "tasks",
  "type": "checklist",
  "initial": [
    { "label": "Book Shinkansen", "done": true },
    { "label": "Pack adapter", "done": false }
  ]
}
```

### Live Source Binding & Coercion (`from`)

When `WidgetDataRefresher` fetches a source field for `state[].from`, exact-type matches are written directly; mismatches apply these limited coercions (anything else is skipped):
- `number` → `text` (formatted via `formatRuntimeNumber`)
- numeric `text` → `number` (`Double(trimmed)`)
- `list` → `checklist` (first 12 items, each truncated to 40 chars, `done: false`)

---

## 4. `derived[]`, Expressions (`Expr`) & `{key}` Interpolation

`derived[]` holds up to **12** named expressions (`{ key, expr }`). The compiler builds a dependency graph, rejects cycles (`expr_cycle`), enforces `MAX_EXPR_DEPTH = 6`, and the runtime evaluates keys in topological order before rendering.

### `Expr` Operand Grammar

Write nested expressions directly (no wrapper objects):

- Literals: `number | string | boolean | null`
- State/derived lookup: `{ "ref": "key" }`
- Operator call: `{ "op": "<opName>", "args": [ ... ] }` (max **6** args)

`cleanupSpecObject` preserves leading/trailing whitespace inside string literals inside `expr` (so `" ml left"` is never trimmed).

### All 20 Expression Operators

| Op | Arity | Input Types | Return Type | Runtime Behavior & Edge Cases |
| --- | --- | --- | --- | --- |
| `add` | 1..6 | `number` | `number` | Sum of all args; returns `null` if any arg is non-numeric. |
| `sub` | 2 | `number` | `number` | `args[0] - args[1]`. |
| `mul` | 1..6 | `number` | `number` | Product of all args. |
| `div` | 2 | `number` | `number` | `args[0] / args[1]`; returns **`0`** when divisor is `0`. |
| `min` | 1..6 | `number` | `number` | Smallest arg. |
| `max` | 1..6 | `number` | `number` | Largest arg. |
| `round` | 1..2 | `number` | `number` | Rounds `args[0]` to `args[1]` decimals (default `0`, clamped `0..6`) using JS `Math.round` parity (`floor(x + 0.5)`). |
| `concat` | 1..6 | Any | `text` | Joins stringified args. Note: booleans become `"true"`/`"false"`, `null` becomes `""`, checklists become `"done/total"`. |
| `coalesce` | 1..6 | Any | Same if uniform, else `any` | Returns first **non-empty** arg (skips `null`, `""`, and empty arrays). |
| `if` | 3 | `[flag, any, any]` | Same if both branches match | **Short-circuits**: evaluates only the selected branch. Condition strictly checks `=== true`. |
| `length` | 1 | `list \| series \| checklist \| text` | `number` | Item count (or UTF-16 length for text in Swift / `.length` in JS). Returns `0` otherwise. |
| `countDone` | 1 | `checklist` | `number` | Count of entries where `done === true`. |
| `eq` | 2 | Any | `flag` | Equality comparison (`===` in TS; `StateValue ==` in Swift, where empty arrays compare equal). |
| `gte` | 2 | `number` | `flag` | `args[0] >= args[1]` (false if non-numeric). |
| `lte` | 2 | `number` | `flag` | `args[0] <= args[1]` (false if non-numeric). |
| `and` | 2..6 | `flag` | `flag` | Logical AND; false if any operand is non-boolean. |
| `or` | 2..6 | `flag` | `flag` | Logical OR; false if any operand is non-boolean. |
| `not` | 1 | `flag` | `flag` | `args[0] !== true`. |
| `exists` | 1 | Any | `flag` | `true` for non-null, non-empty string/array, or any number/flag (including `0` and `false`). |
| `daysUntil` | 1 | `date \| text` | `number` | Signed day difference between parsed date and `now`, both floored to **UTC midnight** (returns `null` if invalid date). Negative = past, `0` = today, positive = future. |

### `{key}` Placeholder Interpolation

Regex: `/\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}/g`. Supported in `text.content`, `badge.label`, `progressBar.label`, `gauge.label`, `actionButton.label`, `stepper.label`, `image.url`, `qrCode.content`, `mapSnapshot.label`, `openURL.url`, `scoreGrid.{left,right}.label`, and `accessory.{title,subtitle}`.

- Lookup order: **`derived` first**, then `state.values`.
- Display formatting: `null`/`undefined` → `"—"` · `number` → `formatRuntimeNumber` · `flag` → `"On"`/`"Off"` · `date` (or ISO string) → `"Mon D"` (UTC) · `checklist` → `"done/total"` · `list`/`series` → `", "`-joined.
- Unknown tokens are left untouched at runtime (rejected by compiler in checked fields).

### `derived[]` Examples

```json
[
  {
    "key": "remaining",
    "expr": { "op": "max", "args": [0, { "op": "sub", "args": [{ "ref": "goal" }, { "ref": "ml" }] }] }
  },
  {
    "key": "daysLeft",
    "expr": { "op": "daysUntil", "args": [{ "ref": "tripDate" }] }
  },
  {
    "key": "countdownLabel",
    "expr": {
      "op": "if",
      "args": [
        { "op": "eq", "args": [{ "ref": "daysLeft" }, 0] },
        "Today",
        {
          "op": "if",
          "args": [
            { "op": "gte", "args": [{ "ref": "daysLeft" }, 1] },
            { "op": "concat", "args": [{ "ref": "daysLeft" }, " days left"] },
            "Started"
          ]
        }
      ]
    }
  },
  {
    "key": "doneCount",
    "expr": { "op": "countDone", "args": [{ "ref": "tasks" }] }
  }
]
```

---

## 5. `sources[]` — Live Data Sources & Built-In Manifests

| Field | Required | Type / Constraint | Description |
| --- | --- | --- | --- |
| `id` | Yes | `KeySchema` | Unique source instance ID referenced by `state[].from.source` and `confirmWrite.source`. |
| `kind` | Yes | `string` (1..48 chars) | Built-in manifest kind (`calendar`, `reminders`, `health`, `weather`) or a user custom source ID from `capabilities.custom`. |
| `params` | No | `Array<{ name (1..40c), value (string<=160c \| number \| bool) }>` (max **8**) | Named parameters passed to the source adapter. |
| `refresh` | No | `"15min" \| "30min" \| "hourly" \| "daily" \| "manual"` | Best-effort background refresh cadence. |

### Built-In Source Manifests

| `kind` | Runs On | Platforms | Permission | `params` | Declared `fields` (`name: type`) | Refresh (`min` / `default`) | `writes` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `calendar` | `device` | `ios`, `android` | `calendar` | — | `eventCount:number`, `meetingTitle:text`, `meetingTime:text`, `meetingLocation:text`, `inMinutes:text`, `meetingTimestamp:date`, `eventTitles:list`, `headline:text`, `kicker:text`, `bullets:list` | `15min` / `15min` | `[]` |
| `reminders` | `device` | `ios` | `reminders` | — | `reminderCount:number`, `reminderTitles:list`, `reminders:checklist` | `15min` / `30min` | `[]` |
| `health` | `device` | `ios`, `android` | `health` | — | `steps:number`, `activeKcal:number`, `stepGoal:number`, `stepGoalPct:number`, `stepsLabel:text`, `kcalLabel:text`, `headline:text`, `kicker:text`, `bullets:list` | `15min` / `30min` | `[]` |
| `weather` | `server` | `ios`, `android` | `location-coarse` | `place:text` (optional, default `"device"`) | `tempC:number`, `tempF:number`, `windMph:number`, `precipProb:number`, `uvIndex:number`, `condition:text`, `tempLabel:text`, `tempCLabel:text`, `windLabel:text`, `precipLabel:text`, `summaryLine:text`, `bestHourLabel:text`, `hourlyTemps:series`, `hourlyLabels:list`, `headline:text`, `kicker:text` | `15min` / `hourly` | `[]` |

**Compiler rules:**
- `calendar` and `reminders` may only be bound when the user prompt explicitly mentions calendar, meetings, schedule, agenda, event, or reminders (`calendar_not_requested`).
- `state[].from.field` must match a declared field name and exact `StateType` (`unknown_field` / `type_mismatch`).
- `action: { "type": "refresh" }` is allowed **only** when `sources[]` is non-empty (`refresh_without_source`).

### `sources[]` Example

```json
{
  "sources": [
    {
      "id": "kyotoWx",
      "kind": "weather",
      "params": [{ "name": "place", "value": "Kyoto" }],
      "refresh": "hourly"
    }
  ],
  "state": [
    { "key": "tempC", "type": "number", "initial": 9, "from": { "source": "kyotoWx", "field": "tempC" } },
    { "key": "condition", "type": "text", "initial": "Clear", "from": { "source": "kyotoWx", "field": "condition" } }
  ]
}
```

---

## 6. `layout` — Shells (6), Slots (5) & Responsive Sizing

### Size Budgets (`family`)

| `family` | Reference Size | Vertical Padding | Compiler Content Budget | Tolerance |
| --- | --- | --- | --- | --- |
| `small` | 158 × 158 pt | 14 pt × 2 | **130 pt** | +4 pt (max 9 non-spacer/divider nodes) |
| `medium` | 338 × 158 pt | 16 pt × 2 | **126 pt** | +4 pt |
| `large` | 338 × 345 pt | 16 pt × 2 | **313 pt** | +4 pt |

On iOS, named shells wrap content in `ViewThatFits(in: .vertical)` to try normal spacing first and a tighter `compact: true` fallback automatically (hiding non-essential `footer` rows on overflow).

### Named Slots

| Slot | Required | Typical Contents |
| --- | --- | --- |
| `header` | No | `hStack` with icon chip, `kicker` text, `spacer`, status `badge` or `Undo` pill |
| `primary` | **Yes** | Main metric, headline, checklist, or full free-form tree (for `stack`) |
| `secondary` | No | `progressRing`, `activityRings`, `barChart`, `sparkline`, `heatmap`, `miniCalendar`, or `dotMatrix` |
| `actions` | No | `quickAddRow`, `stepper`, `statePicker`, `toggleButton`, or `actionButton` |
| `footer` | No | Subtle caption, metadata line, or secondary action |

### All 6 Layout Shells

| Shell | Small | Medium | Large |
| --- | --- | --- | --- |
| `heroMetric` | `header` → `primary` → `actions` (or interactive `footer`) | `header` → (`primary` + `actions` left, `secondary` right; or `primary` + `actions` side-by-side) → `footer` if no `actions` | `header` → `primary` → `secondary` → `actions` (or `footer`) |
| `splitRing` | `header` → `primary` beside `secondary` (ring `52pt`) → `actions` | 2 columns: left (`header`, `primary`, `actions` or `footer` if header has no buttons) + right `secondary` (`progressRing`/`activityRings` upsized to **`82pt`**) | `header` → `primary` beside `secondary` (ring **`92pt`**) → `1pt` divider → `actions` → `footer` |
| `chartCard` | `header` → `primary` → `secondary` → `actions` | `header` → `primary` with inline `actions` (or inline compact `footer`) → `secondary` | `header` → `primary` → `secondary` → `actions` → `footer` |
| `checklistCard` | `header` → `primary` → `actions` (`secondary` hidden) | `header` → `secondary` → spacious `primary` checklist → `actions` | `header` → `secondary` → spacious `primary` checklist → `actions` → `footer` |
| `countdownHero` | `header` → `primary` → `actions` (or `footer`) | `header` → `primary` left + `secondary` right → `actions` → `footer` | `header` → `primary` → `1pt` divider → `secondary` → `actions` → `footer` |
| `stack` | **ONLY `slots.primary` allowed.** Compiler rejects `header`, `secondary`, `actions`, or `footer`. When root is an un-surfaced `vStack` with `>= 2` children and no explicit `spacer`/flexible node (`scoreGrid`, `checklist`, `miniCalendar`), iOS inserts a flexible `Spacer` after child `0` when expanding to fill height. | Same | Same |

### `showIn` Visibility Filter

Every node accepts optional `showIn: Array<"small" | "medium" | "large">` (1..3 items). When set, the node renders only when the current widget family is listed.

### `stack` Layout Example

```json
{
  "shell": "stack",
  "slots": {
    "primary": {
      "type": "vStack",
      "spacing": 8,
      "align": "leading",
      "children": [
        { "type": "text", "content": "ESPRESSO", "style": "kicker", "color": "amber" },
        { "type": "text", "content": "18g -> 36g", "style": "metric" },
        { "type": "spacer" },
        { "type": "text", "content": "Balanced", "style": "caption", "color": "muted", "showIn": ["medium", "large"] }
      ]
    }
  }
}
```

---

## 7. UI AST Nodes — Complete Reference (All 34 Nodes)

Every node has `type` (literal) and optional `showIn?: Family[]`. Below are all **34** node types grouped by schema category.

### 7.1 Containers (6)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `vStack` | `children: Node[]` (<=16, req), `spacing?: 0..40` (def `8`), `align?: leading\|center\|trailing` (def `leading`), `surface?: ColorToken` | Clamps spacing to `<=5` on `small`, `<=6` on `medium`. On short heights with `>4` non-spacer children, wraps in `ViewThatFits` trimming to first 4. `surface` wraps in frosted rounded card (`+9pt` pad short / `+11pt` tall on iOS; `+14pt` in height estimator). |
| `hStack` | `children: Node[]` (<=16, req), `spacing?: 0..40` (def `8`), `surface?: ColorToken` | Clamps spacing to `<=5` on `small`, `<=6` on `medium`. Supports frosted `surface` card. |
| `zStack` | `children: Node[]` (<=12, req), `align?: leading\|center\|trailing` (def `center`), `surface?: ColorToken` | Horizontal-only alignment (`leading`, `center`, `trailing`). Overlays children back-to-front. Supports `surface`. |
| `grid` | `columns: int 1..4` (req), `children: Node[]` (<=16, req), `spacing?: 0..32` (def `8`) | Renders `LazyVGrid` with flexible equal-width columns. |
| `spacer` | — | Flexible space (`minLength: 4` on iOS). Ignored by height estimator and `small` 9-node count. |
| `divider` | — | `1pt` horizontal hairline at `18%` ink opacity. Ignored by `small` 9-node count. |

```json
{
  "type": "vStack",
  "spacing": 6,
  "align": "leading",
  "surface": "amber",
  "children": [
    { "type": "text", "content": "DOSE", "style": "kicker", "color": "amber" },
    { "type": "text", "content": "{grams} g", "style": "headline" }
  ]
}
```

### 7.2 Media (4)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `icon` | `name: IconName` (req, 276 values), `size?: 10..64` (def `16`), `color?: ColorToken`, `chip?: bool` | Mapped from `shared/icons.json` (SF Symbols / Material Symbols). Raw SF Symbols are rejected (`unknown_icon`). `chip: true` adds a tinted rounded square (`size + 8pt` on `small`, `size + 12pt` on M/L). |
| `image` | `url: string` (1..512, HTTPS or `{key}`, req), `width?: 16..360`, `height?: 16..360`, `cornerRadius?: 0..180` (def `12`), `fit?: fill\|fit` (def `fill`), `circular?: bool`, `fallbackIcon?: IconName` | Compiler checks HTTPS URL or `text` state placeholder. iOS renders from App Group disk cache (`WidgetMediaCache`); shows `fallbackIcon` (default `photo`) placeholder when uncached. |
| `qrCode` | `content: string` (1..512, req, supports `{key}`), `size?: 36..220`, `color?: ColorToken` | iOS clamps rendered box to `<=68pt` (`small`), `<=78pt` (`medium`), `<=120pt` (`large`) on a solid white rounded card (`padding: 6`, `cornerRadius: 10`). Note: `color` is accepted in schema but ignored on iOS to preserve scannability. |
| `mapSnapshot` | `latitude: num \| {ref}` (req), `longitude: num \| {ref}` (req), `label?: string<=40`, `width?: 40..360`, `height?: 40..240` (def `72` S / `96` M-L), `cornerRadius?: 0..40` (def `12`) | Compiler checks literal bounds (`lat -90..90`, `lon -180..180`) and `{ref}` type `number`. Loads cached light/dark snapshot from App Group; falls back to coordinates + map icon when offline; renders `label` in a bottom-leading dark capsule. |

```json
{ "type": "icon", "name": "drop", "size": 14, "color": "mint", "chip": true }
```
```json
{ "type": "image", "url": "{coverUrl}", "height": 88, "cornerRadius": 12, "fit": "fill", "fallbackIcon": "photo" }
```
```json
{ "type": "qrCode", "content": "https://aiwidgetmaker.app", "size": 90 }
```
```json
{ "type": "mapSnapshot", "latitude": 34.9858, "longitude": 135.7588, "label": "Kyoto Station", "height": 96 }
```

### 7.3 Text & Lists (4)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `text` | `content: string<=240` (req, supports `{key}`), `style: caption\|kicker\|body\|headline\|metric` (req), `maxLines?: int 1..6`, `color?: ColorToken` | Base point sizes: `caption` **11**, `kicker` **12** (`10.5` on `small`, auto-uppercased, tracked `0.35/0.75`), `body` **13**, `headline` **20** (bold), `metric` **30** (heavy, `-0.4` tracking). Uses `monospacedDigit()`. On `small`: `kicker`/`metric` force `1` line, `headline` defaults `2`, others `1` (or `min(maxLines, 4)`). |
| `badge` | `label: string 1..48` (req, supports `{key}`), `color: ColorToken` (req) | Compact capsule pill with tinted surface background and `0.7pt` subtle border. Font `10pt` (`small`) / `11pt` (M/L), bold, single line. |
| `deltaBadge` | `value: Key` (`number`, req), `suffix?: string<=12`, `positiveColor?: ColorToken` (def `green`), `negativeColor?: ColorToken` (def `red`) | Prepends `↑ +`, `↓ `, or `→ `. Renders as `muted` badge when value equals `0`. |
| `bulletList` | `items: Key` (`list`, req), `fallback?: string[]` (<=8, each <=80c) | **Forbidden on `small`** by compiler (also returns `EmptyView` on iOS). Renders `5pt` dot + `13pt` text (`lineLimit: 2`). |

```json
{ "type": "text", "content": "{ml} ml", "style": "metric", "maxLines": 1 }
```
```json
{ "type": "badge", "label": "{status}", "color": "amber" }
```
```json
{ "type": "deltaBadge", "value": "changePct", "suffix": "%", "positiveColor": "mint", "negativeColor": "coral" }
```
```json
{ "type": "bulletList", "items": "headlines", "fallback": ["No items yet"] }
```

### 7.4 Progress (5)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `dotMatrix` | `dots: int 1..20` (req), `value: Key` (`number`, req), `goal: Key` (`number`, req), `color?: ColorToken` | Filled count = `round(value / goal * dots)` clamped `0..dots`. Renders `6pt`-tall rounded segments in an `hStack`. |
| `progressBar` | `value: Key` (`number`, req), `goal: Key` (`number`, req), `label?: string<=64` (supports `{key}`), `color?: ColorToken` | `8pt`-tall capsule bar (`minWidth: 6pt` fill). When `label` is provided, renders a header row with `label` left and auto-computed `{pct}%` right. |
| `progressRing` | `value: Key` (`number`, req), `goal: Key` (`number`, req), `unit?: string<=16`, `color?: ColorToken` | Diameter defaults `50pt` (S) / `60pt` (M) / `72pt` (L); upsized to `52/82/92pt` inside `splitRing`. Shows `val/goal` inside; `unit` uppercase label renders only when diameter `>= 80pt` and `unit.length <= 8`. |
| `activityRings` | `rings: [{ label 1..24c, value: Key, goal: Key, color }]` (**1..3**, req), `size?: 36..140` | Concentric progress rings. On `small` capped at `62pt`; on `medium` capped at `84pt` (**compiler rejects `size > 90` on `medium`**). |
| `gauge` | `value: Key` (`number`, req), `min?: num` (def `0`), `max: num` (`> min`, req), `label?: string<=24` (`{key}`), `unit?: string<=16`, `style?: arc\|linear` (def `linear` on iOS), `color?: ColorToken` | Clamps value to `[min, max]`. Uses native SwiftUI `.accessoryCircularCapacity` (`arc`) or `.accessoryLinearCapacity` (`linear`). |

```json
{ "type": "dotMatrix", "dots": 8, "value": "glasses", "goal": "goal", "color": "cyan" }
```
```json
{ "type": "progressBar", "value": "doneCount", "goal": "totalCount", "label": "Tasks", "color": "mint" }
```
```json
{ "type": "progressRing", "value": "ml", "goal": "goal", "unit": "ml", "color": "mint" }
```
```json
{
  "type": "activityRings",
  "size": 76,
  "rings": [
    { "label": "Move", "value": "move", "goal": "moveGoal", "color": "coral" },
    { "label": "Steps", "value": "steps", "goal": "stepGoal", "color": "mint" }
  ]
}
```
```json
{ "type": "gauge", "value": "score", "min": 0, "max": 100, "label": "Readiness", "unit": "pts", "style": "arc", "color": "amber" }
```

### 7.5 Charts (4)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `barChart` | `values: Key` (`series`, req), `labels?: Key` (`list`), `maxBars?: int 2..14` (def `7`), `color?: ColorToken`, `highlightColor?: ColorToken`, `barColors?: ColorToken[]` (<=14) | Displays suffix `maxBars` values (**compiler rejects `maxBars > 5` on `small`**). Height `36/50pt` (S/M without/with labels) or `78/96pt` (L). Highlights final bar using `highlightColor` or `100%` opacity vs `68%` for earlier bars; hides when series is empty. |
| `sparkline` | `values: Key` (`series`, req), `color?: ColorToken`, `filled?: bool` (def `true`), `height?: 16..120` (def `38` S/M, `56` L) | Smooth cubic Bézier line over suffix `32` points with optional gradient fill and glowing endpoint dot. Returns `EmptyView` when `< 2` points. |
| `heatmap` | `values: Key` (`series`, req), `columns: int 3..14` (req), `color?: ColorToken`, `maxIntensity?: num > 0` | Max `columns * 6` trailing cells. Auto-widens to `14` columns on short heights when `values.length >= 20` and `columns <= 7`. Maps normalized intensity into 5 opacity tiers (`0`, `<0.25`, `<0.5`, `<0.75`, `>=0.75`). |
| `stackedBar` | `segments: [{ label 1..24c, value: Key, color }]` (**2..6**, req), `height?: 6..28` (def `10`), `legend?: bool` (def `false`) | Proportional horizontal capsule bar. When `total == 0`, divides equally. `legend` hides on `small` and shows up to 4 items on M/L. |

```json
{ "type": "barChart", "values": "weekly", "labels": "days", "maxBars": 7, "color": "blue", "highlightColor": "cyan" }
```
```json
{ "type": "sparkline", "values": "hourlyTemps", "color": "amber", "filled": true, "height": 48 }
```
```json
{ "type": "heatmap", "values": "history", "columns": 7, "color": "mint", "maxIntensity": 1 }
```
```json
{
  "type": "stackedBar",
  "height": 10,
  "legend": true,
  "segments": [
    { "label": "Deep", "value": "deepHrs", "color": "indigo" },
    { "label": "REM", "value": "remHrs", "color": "purple" },
    { "label": "Light", "value": "lightHrs", "color": "cyan" }
  ]
}
```

### 7.6 Calendar & Dates (3)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `weekStrip` | `highlightedDays?: Key` (`series` of day-of-month `1..31`), `color?: ColorToken` | 7-day horizontal strip for the current week (Sun–Sat). Highlights today as a solid accent circle and marked days with tinted fill + dot. |
| `miniCalendar` | `highlightedDays?: Key` (`series`), `color?: ColorToken` | Auto-adapts by family: `small` renders 7-day `weekStrip`; `medium` renders 14-day two-week grid; `large` renders full current month (up to 42 cells). |
| `relativeDate` | `date: Key` (`date`, req), `style?: relative\|timer\|offset` (def `relative`), `fallback?: string<=48`, `color?: ColorToken` | When `date` is `>= 24h` away and `style` is `relative`/`timer`, renders static human text (`"Tomorrow"`, `"N days"`, `"Nd ago"`). Under `24h` (or `offset`), uses native live SwiftUI `Text(date, style:)`. Renders `fallback` (or `"—"`) when `null`. |

```json
{ "type": "weekStrip", "highlightedDays": "activeDays", "color": "mint" }
```
```json
{ "type": "miniCalendar", "highlightedDays": "activeDays", "color": "amber" }
```
```json
{ "type": "relativeDate", "date": "tripDate", "style": "relative", "fallback": "Set a date" }
```

### 7.7 Interactive (7)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `scoreGrid` | `left: ScoreTile`, `right: ScoreTile` (`{ label 1..24c, value: Key(num), color?, action }`) | Dual full-height tap-to-score tiles (`30pt` S/M, `38pt` L heavy metric). Both tiles count as self-rendered refs for `value`. |
| `checklist` | `items: Key` (`checklist` **state**, req), `checkedColor?: ColorToken` | **Forbidden on `small`**. Shows up to `4` items on `medium` (2-col) and `8` items on `large` (1-col if `<= 3` items, else 2-col). Tapping dispatches `toggleItem(key, index)`. |
| `actionButton` | `label: string 1..28` (req, `{key}`), `tone?: whitePill\|primary\|subtle\|undoPill` (def `primary`), `color?: ColorToken`, `action: Action` (req) | Expands full width when placed in `slots.actions` on `small`. `undoPill` uses compact `28pt` height on short frames. |
| `toggleButton` | `label: string 1..28` (req), `value: Key` (`flag` **state**, req), `onLabel?: <=16c` (def `"ON"`), `offLabel?: <=16c` (def `"OFF"`), `onColor?`, `offColor?`, `icon?: IconName` | Self-displaying control (exempt from dead-control check). Tapping dispatches `toggleFlag(value)`. |
| `stepper` | `value: Key` (`number` **state**, req), `step: num > 0 && <= 10000` (req), `label?: <=24c` (`{key}`), `unit?: <=16c`, `color?: ColorToken` | Renders `-` (`-abs(step)`), current formatted value, and `+` (`+abs(step)`). **Labeled stepper is forbidden on `small`.** |
| `quickAddRow` | `value: Key` (`number` **state**, req), `amounts: num[]` (**2..4** non-zero, req), `unit?: <=12c`, `color?: ColorToken` | **Forbidden on `small`**. Compiler emits `layout_density` warning when `amounts.length > 3`. |
| `statePicker` | `value: Key` (`choice` **state**, req), `color?: ColorToken` | Self-displaying control. On M/L with `<= 4` options, renders horizontal `.set` pills with `ViewThatFits` fallback to a compact `.cycle` pill; on `small` or `> 4` options, renders `.cycle` pill directly. |

```json
{
  "type": "scoreGrid",
  "left": { "label": "Home", "value": "home", "color": "cyan", "action": { "type": "increment", "key": "home", "step": 1 } },
  "right": { "label": "Away", "value": "away", "color": "coral", "action": { "type": "increment", "key": "away", "step": 1 } }
}
```
```json
{ "type": "checklist", "items": "tasks", "checkedColor": "mint" }
```
```json
{ "type": "actionButton", "label": "Undo", "tone": "undoPill", "action": { "type": "undo" } }
```
```json
{ "type": "toggleButton", "label": "Live", "value": "isLive", "onLabel": "LIVE", "offLabel": "OFF", "onColor": "coral", "icon": "dot" }
```
```json
{ "type": "stepper", "value": "delayMin", "label": "Delay", "step": 1, "unit": "min", "color": "amber" }
```
```json
{ "type": "quickAddRow", "value": "ml", "amounts": [250, 500], "unit": "ml", "color": "mint" }
```
```json
{ "type": "statePicker", "value": "round", "color": "amber" }
```

### 7.8 Conditional (1)

| Node | Properties | Engine Behavior & Constraints |
| --- | --- | --- |
| `when` | `condition: Expr` (must infer boolean `flag`, req), `show: Node` (req), `otherwise?: Node` | Compiler validates refs and expressions in **both** branches and counts `max(height(show), height(otherwise))` in height budget. Renders `EmptyView` when false and `otherwise` is omitted. |

```json
{
  "type": "when",
  "condition": { "op": "gte", "args": [{ "ref": "ml" }, { "ref": "goal" }] },
  "show": { "type": "badge", "label": "Goal reached", "color": "mint" },
  "otherwise": { "type": "text", "content": "{remaining} ml left", "style": "caption", "color": "muted" }
}
```

---

## 8. Interactive Actions (All 10 Types) & Undo Mechanics

Mutating actions push `{ key, previous }` onto `state.undo` (FIFO cap of **20** entries). Compiler enforces **dead-control detection**: mutating controls for `number` keys must target a key read directly or transitively (through `derived`) by a visible node; `undo` requires at least one mutating control anywhere in the widget.

| `type` | Properties | Compiler Rules | Runtime Behavior |
| --- | --- | --- | --- |
| `increment` | `key` (num state), `step` (finite, `!= 0`), `wrap?: bool` | `key` must be in `state[]` (`type: "number"`). | Adds `step`; wraps `[min, max]` if `wrap: true`, else clamps. No-op (no undo push) if value didn't change. |
| `toggleItem` | `key` (checklist state), `index: int >= 0` | `index < initial.length`. | Flips `done` at `index` and pushes prior checklist array to `undo`. |
| `toggleFlag` | `key` (flag state) | `key` must be in `state[]` (`type: "flag"`). | Flips boolean flag and pushes prior value to `undo`. |
| `cycle` | `key` (choice state) | `key` must be in `state[]` (`type: "choice"`). | Advances to `(currentIndex + 1) % options.length` and pushes undo. |
| `set` | `key` (choice state), `value` (1..20c) | `value` must exist in `options`. | Sets choice to `value` (no-op if unchanged) and pushes undo. |
| `undo` | — | Requires at least one mutating control in the widget. | Pops the most recent entry from `state.undo` and restores `state.values[key]`. |
| `openURL` | `url` (1..512c, HTTPS or `{key}`) | Must resolve to valid `https://` URL (or `text` state/derived placeholder). | Opens URL via SwiftUI `Link`. |
| `refresh` | — | Requires non-empty `spec.sources`. | Triggers `WidgetDataRefresher.refresh()` on tap. |
| `askAI` | — | Always valid. | Opens `aiwidgetmaker://ask?widgetId=<id>` inside the app. |
| `confirmWrite` | `source: Key`, `write: string 1..64`, `args?: [{ name 1..40, value: string\|num\|bool }]` (<=8) | `source` must be declared in `spec.sources`, and `write` must be declared in that source's `writes`. | 5-second double-tap safeguard before calling the write tool (blocked if source is `readOnly` and tool name looks mutating). |

### Action JSON Examples

```json
{ "type": "increment", "key": "count", "step": 1, "wrap": false }
```
```json
{ "type": "toggleItem", "key": "tasks", "index": 0 }
```
```json
{ "type": "toggleFlag", "key": "isLive" }
```
```json
{ "type": "cycle", "key": "round" }
```
```json
{ "type": "set", "key": "round", "value": "Q4" }
```
```json
{ "type": "undo" }
```
```json
{ "type": "openURL", "url": "https://github.com/pulls" }
```
```json
{ "type": "refresh" }
```
```json
{ "type": "askAI" }
```
```json
{
  "type": "confirmWrite",
  "source": "myMcp",
  "write": "mark_done",
  "args": [{ "name": "itemId", "value": "abc-123" }]
}
```

---

## 9. `accessory` — iOS Lock Screen Summary

Optional read-only configuration rendered on iOS `.accessoryCircular`, `.accessoryRectangular`, and `.accessoryInline` Lock Screen widgets (ignored on Android). Interactive controls are not supported in Lock Screen accessories.

| Property | Required | Type / Constraint | Notes |
| --- | --- | --- | --- |
| `title` | Yes | `string` (1..40 chars) | Supports `{key}` interpolation. |
| `subtitle` | No | `string` (<=40 chars) | Supports `{key}` interpolation. |
| `icon` | No | `IconName` | Validated against `shared/icons.json`. |

```json
{
  "accessory": {
    "title": "{ml} ml",
    "subtitle": "{remaining} left",
    "icon": "drop"
  }
}
```

---

## 10. Compiler Normalization & Validation Quick Reference

### Lossless Cleanups (`cleanupSpecObject`)

Before schema checks run, the compiler performs **lossless** cleanups only:
- Drops `null` optional properties (preserving `date.initial: null` and `null` inside `expr.args`).
- Trims strings (preserving leading/trailing spaces inside `expr` string literals).
- Canonicalizes enum casing (e.g., `"MEDIUM"` → `"medium"`, `"Mint"` → `"mint"`).
- Coerces numeric strings in known numeric properties (`spacing`, `size`, `height`, `max`, `step`, `index`, `initial` for `number`/`series`, etc.).
- Prepends `#` to bare 6-digit hex strings inside `style.custom.{bg, bgEnd, ink}`.
- Coerces `"format": "2"` to `2`.

### Hard Rejections Checklist (Pass on First Try)

| Rule / Error Code | Fix |
| --- | --- |
| `layout_rule` (`stack`) | Put everything inside `slots.primary`; omit `header`, `secondary`, `actions`, `footer`. |
| `layout_overflow` | Stay within content height budget (`small`: `130pt`, `medium`: `126pt`, `large`: `313pt`, `+4pt` tolerance). Remove extra `surface` wrappers (`+14pt` each in estimator) or trim rows. |
| `layout_rule` (`small`) | Keep non-spacer/divider nodes `<= 9`. Avoid `checklist`, `quickAddRow`, `bulletList`, labeled `stepper`, and `barChart` with `maxBars > 5`. |
| `unknown_icon` | Pick semantic icon names from `shared/icons.json` (276 values), never raw SF Symbols. |
| `unknown_ref` / `type_mismatch` | Every `{key}`, `{ ref }`, and node key must exist in `state[]` or `derived[]` with the expected type; mutating controls must target `state[]` (not `derived[]`). |
| `expr_arity` / `expr_depth` / `expr_cycle` | Match exact operator arities, keep nesting depth `<= 6`, and keep `derived[]` acyclic. |
| `dead_control` | Display every mutated `number` key (directly or via a rendered `derived` key), and include `undo` only when at least one mutating control exists. |
| `refresh_without_source` | Only include `{ "type": "refresh" }` when `spec.sources` is non-empty. |
| `calendar_not_requested` | Bind `calendar` or `reminders` only when the user explicitly asks about calendar, meetings, schedule, agenda, events, or reminders. |
| `url_not_https` | All `openURL.url` and `image.url` values must use `https://` (or a `text` state placeholder). |
