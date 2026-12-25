# AI Widget Maker — Architecture, Flow & Schema LLD

> **Scope:** Current production design of **Widget Engine v2 (`format: 2`)** across iOS (`AIWidgetMaker`, `AIWidgetMakerWidgets`, `SharedKit`), Cloudflare Worker (`BackendProxy`), Streamable HTTP MCP (`/mcp`), and Web/MCP Preview.  
> **Snapshot Date:** December 25, 2026  
> **Status:** Updated after shipping Wave 1 + Generic Visual Engine (iOS-focused: hex colors, `shape`/`path` drawing, container box modifiers, per-node typography, `sf:` symbols, `abs`/`plural`/local `daysUntil`, auto-midnight WidgetKit rollover, `reset`/`batch`/`pushSeries`/generic `set`, `.systemExtraLarge`, `accessory.progress`, and `WidgetCustomizerSheet` `date`/`list`/`source.params` editors).

---

## Table of Contents

1. [System Architecture & Topology](#1-system-architecture--topology)
2. [End-to-End Flows (Current Behavior)](#2-end-to-end-flows-current-behavior)
   - [Flow A — Hosted In-App Generation](#flow-a--hosted-in-app-generation-post-v1generate)
   - [Flow B — BYOK Relay Generation](#flow-b--byok-relay-generation-post-v1generate--continue)
   - [Flow C — External Assistant MCP & Universal Link Import](#flow-c--external-assistant-mcp--universal-link-import)
   - [Flow D — WidgetKit Timeline Refresh & Home Screen Taps](#flow-d--widgetkit-timeline-refresh--home-screen-taps)
3. [Widget Engine v2 Schema Reference (`format: 2`)](#3-widget-engine-v2-schema-reference-format-2)
   - [Top-Level Spec & Hard Limits](#top-level-spec--hard-limits)
   - [Design Tokens & Media Registries](#design-tokens--media-registries)
   - [Typed State Declarations (8 Kinds)](#typed-state-declarations-8-kinds)
   - [Expression Operators (20 Ops) & Interpolation](#expression-operators-20-ops--interpolation)
   - [Layout Shells (6) & Named Slots (5)](#layout-shells-6--named-slots-5)
   - [UI AST Node Catalog (34 Types)](#ui-ast-node-catalog-34-types)
   - [Interactive Actions (10 Types) & Undo Stack](#interactive-actions-10-types--undo-stack)
   - [Lock Screen Accessory Summary](#lock-screen-accessory-summary)
   - [Canonical Example (`format: 2`)](#canonical-example-format-2)
4. [9-Stage Deterministic Compiler Pipeline](#4-9-stage-deterministic-compiler-pipeline)
5. [Data Sources, Permissions & Storage LLD](#5-data-sources-permissions--storage-lld)
6. [Cross-Platform Runtime Parity & Preview Pipeline](#6-cross-platform-runtime-parity--preview-pipeline)
7. [Cloudflare Worker HTTP & MCP Endpoint Reference](#7-cloudflare-worker-http--mcp-endpoint-reference)
8. [Verified Gaps, Known Bugs & 3-Wave Improvement Roadmap](#8-verified-gaps-known-bugs--3-wave-improvement-roadmap)

---

## 1. System Architecture & Topology

AI Widget Maker is built around a **single declarative JSON specification (`format: 2`)** compiled deterministically on the backend and executed natively on-device with zero executable code. Every surface — hosted AI, BYOK AI, external MCP assistants (ChatGPT, Claude, Gemini), web previews, iOS WidgetKit, and Android shared models — shares the same typed contract.

```mermaid
flowchart TB
  subgraph Assistants["External AI Assistants"]
    GPT["ChatGPT (Plugin)"]
    CLAUDE["Claude (Connector)"]
    GEMINI["Gemini (Custom MCP / CLI)"]
  end

  subgraph Clients["Native & Web Clients"]
    IOS_APP["iOS App (AIWidgetMaker)"]
    WIDGET_EXT["WidgetKit Extension (AIWidgetMakerWidgets)"]
    SHARED_KIT["SharedKit (Swift Runtime + Renderer)"]
    ANDROID["Android (android/shared-kit)"]
    WEB_PREVIEW["Web & MCP App Preview (preview-src)"]
  end

  subgraph OnDevice["iOS On-Device Storage & Frameworks"]
    APP_GROUP["App Group Container (group.app.aiwidgetmaker.shared)"]
    KEYCHAIN["Keychain (API Keys, Session JWT, MCP Tokens)"]
    SWIFTDATA["SwiftData (App Persistence)"]
    EVENTKIT["EventKit (Calendar & Reminders)"]
    HEALTHKIT["HealthKit (Flag-Gated Off)"]
  end

  subgraph Edge["Cloudflare Edge (BackendProxy / aiwidgetmaker-api)"]
    WORKER["Cloudflare Worker (src/index.ts)"]
    MCP_SRV["MCP Server (/mcp JSON-RPC)"]
    V2_API["Engine v2 Routes (/v1/generate, /v1/compile, /v1/data)"]
    IMPORTS["Import & AASA Routes (/v1/imports, /open/*)"]
    COMPILER["9-Stage Compiler (src/engine/compile)"]
    GW["Cloudflare AI Gateway (Workers AI / Models)"]
    D1["Cloudflare D1 (aiwidgetmaker-db)"]
  end

  subgraph External["External APIs & Providers"]
    BYOK_API["OpenAI / Anthropic / Gemini APIs (Direct from Device)"]
    OPEN_METEO["Open-Meteo Weather API"]
    CUSTOM_SRC["User REST / RSS / Remote MCP Servers"]
  end

  GPT -->|"Streamable HTTP JSON-RPC"| MCP_SRV
  CLAUDE -->|"Streamable HTTP JSON-RPC"| MCP_SRV
  GEMINI -->|"Streamable HTTP JSON-RPC"| MCP_SRV

  MCP_SRV --> COMPILER
  MCP_SRV --> D1
  MCP_SRV -->|"HTML Preview Resource"| WEB_PREVIEW
  IMPORTS -->|"Universal Link /open/id"| IOS_APP

  IOS_APP -->|"HTTPS + Bearer JWT"| V2_API
  IOS_APP -->|"BYOK Key stays on device"| BYOK_API
  IOS_APP --> SHARED_KIT
  WIDGET_EXT --> SHARED_KIT
  SHARED_KIT --> APP_GROUP
  IOS_APP --> KEYCHAIN
  IOS_APP --> SWIFTDATA
  SHARED_KIT --> EVENTKIT
  SHARED_KIT --> HEALTHKIT
  SHARED_KIT --> OPEN_METEO
  SHARED_KIT --> CUSTOM_SRC

  V2_API --> COMPILER
  V2_API --> GW
  V2_API --> D1
  V2_API --> OPEN_METEO
  WORKER --> MCP_SRV
  WORKER --> V2_API
  WORKER --> IMPORTS
  ANDROID -.->|"Mirrors JSON Schema & Spec"| COMPILER
```

### Core Architectural Principles

- **Fail-closed declarative AST:** Specs are pure JSON validated against Zod schemas, symbol tables, expression type checks, capability checks, and layout height budgets. No JS/Swift/shell code ever enters a widget.
- **Zero-credit wasted builds:** Hosted AI runs up to 3 attempts (1 initial + 2 compiler-guided repairs) and deducts credits **only** after `compile()` returns `ok: true`.
- **Single-source registries:** Icons (`shared/icons.json`, 276 semantic icons), fonts (`shared/fonts.json`, 11 tokens), themes (`BackendProxy/src/themes.ts`, 12 themes), and source manifests (`BackendProxy/src/sources/manifests/`) drive prompts, validation, MCP output, and clients.
- **Privacy by design:** BYOK API keys never leave iOS Keychain; BYOK prompts/outputs are redacted in D1 logs (`"[byok-redacted]"`). Temporary MCP share links expire after 24 hours.

---

## 2. End-to-End Flows (Current Behavior)

### Flow A — Hosted In-App Generation (`POST /v1/generate`)

Used when the user creates or edits a widget inside the iOS app using hosted credits.

```mermaid
sequenceDiagram
  autonumber
  actor User
  participant App as iOS App (AIWidgetMaker)
  participant Worker as Cloudflare Worker (/v1/generate)
  participant D1 as D1 (aiwidgetmaker-db)
  participant GW as Cloudflare AI Gateway
  participant Comp as 9-Stage Compiler
  participant Store as AppGroupStore + WidgetKit

  User->>App: Enter prompt ("Daily water tracker")
  App->>Worker: POST /v1/generate (Bearer JWT, mode, prompt, capabilities, baseSpec?)
  Worker->>D1: Resolve account & verify balance + rate limits
  alt Build cache eligible & hit
    D1-->>Worker: Cached valid response
  else Cache miss or edit
    loop attempt = 1..3 (MAX_GENERATION_ATTEMPTS = 3)
      Worker->>GW: Run model (build/edit/repair routing)
      GW-->>Worker: Raw JSON envelope {designBrief, notice, spec}
      Worker->>Comp: compile(rawOutput, {mode, prompt, baseSpec, capabilities})
      alt ok == true
        Comp-->>Worker: Compiled Spec + initial WidgetState + warnings
      else ok == false
        Comp-->>Worker: Structured CompileError[] (path, code, message, hint)
        Note over Worker,GW: Feed errors back into repair prompt (attempt + 1)
      end
    end
  end
  alt Valid compiled spec
    Worker->>D1: Deduct credits & log generation (async via waitUntil)
    Worker-->>App: 200 {status: "done", spec, state, notice, warnings, remainingBalance}
    App->>Store: Save id-spec.json, id-v2-state.json & widgets-index.json
    App->>Store: WidgetCenter.reloadAllTimelines()
  else All 3 attempts failed
    Worker-->>App: 200/422 {status: "failed", errors, creditsDeducted: 0}
  end
```

### Flow B — BYOK Relay Generation (`POST /v1/generate` + `/continue`)

Used when the user configures their own OpenAI, Anthropic, or Gemini API key. The **Worker never sees the user's API key**; the device relays provider traffic directly while the Worker remains the compiler and repair orchestrator.

```mermaid
sequenceDiagram
  autonumber
  participant App as iOS App (Keychain holds API key)
  participant Worker as Cloudflare Worker
  participant D1 as D1 (generation_sessions)
  participant Comp as 9-Stage Compiler
  participant LLM as User AI Provider (OpenAI/Anthropic/Gemini)

  App->>Worker: POST /v1/generate (engine: "byok", provider, model, prompt, capabilities)
  Worker->>D1: Create session (TTL 10 min, attempt = 1, schema_fallback = 0)
  Worker-->>App: {status: "relay", sessionId, phase, request: ProviderRelayRequest}

  loop Up to 3 attempts (MAX_GENERATION_ATTEMPTS = 3)
    App->>LLM: Direct HTTPS call using on-device API key
    LLM-->>App: HTTP status + raw provider body
    App->>Worker: POST /v1/generate/continue (sessionId, providerStatus, providerBody)
    alt HTTP >= 400 on attempt 1 and schema_fallback == 0
      Worker->>D1: Set schema_fallback = 1
      Worker-->>App: {status: "relay", request without strict JSON Schema}
    else HTTP 2xx
      Worker->>Comp: extractProviderOutput() -> compile()
      alt ok == true
        Worker->>D1: Delete session + write redacted log ("[byok-redacted]")
        Worker-->>App: {status: "done", spec, state, notice, warnings, creditsDeducted: 0}
      else Compile failed & attempt < 3
        Worker->>D1: Increment attempt, store last_output & last_errors_json
        Worker-->>App: {status: "relay", phase: "Polishing layout fit...", repair request}
      else Attempt == 3 failed
        Worker->>D1: Delete session + write redacted error codes
        Worker-->>App: {status: "failed", code: "generation_failed", errors, creditsDeducted: 0}
      end
    end
  end
```

### Flow C — External Assistant MCP & Universal Link Import

Used by ChatGPT (Plugin), Claude (Connector), and Gemini (Custom MCP / CLI) against `https://aiwidgetmaker.app/mcp`.

```mermaid
sequenceDiagram
  autonumber
  actor User
  participant AI as ChatGPT / Claude / Gemini
  participant MCP as MCP Server (/mcp)
  participant Comp as 9-Stage Compiler
  participant D1 as D1 (widget_imports)
  participant Page as /open/id & Web Preview
  participant App as iOS App (MCPImportService)

  User->>AI: "Build a Kyoto countdown widget"
  AI->>MCP: tools/call get_widget_schema (format: 2)
  MCP-->>AI: themes, fonts, icons (276), catalog, rules, jsonSchema, examples
  Note over MCP,AI: Current gap: BUILTIN_SOURCE_MANIFESTS are not included in get_widget_schema
  AI->>MCP: tools/call create_widget (spec_json, state_json?)
  MCP->>Comp: compile(workingSpec, {mode: "build", prompt, capabilities})
  alt Invalid spec
    Comp-->>MCP: CompileError[]
    MCP-->>AI: {ok: false, errors, compile_errors}
  else Valid spec
    MCP->>D1: INSERT widget_imports (id, sha256(edit_token), spec_json, snapshot_json, expires_at +24h)
    MCP-->>AI: {ok: true, id, edit_token, import_url, previewV2} + ui://ai-widget-maker/preview.html
  end

  opt Iterative edit loop
    AI->>MCP: tools/call get_widget (id)
    MCP-->>AI: Full spec + state + expires_at
    AI->>MCP: tools/call update_widget (id, edit_token, spec_json)
    MCP->>D1: Verify sha256(edit_token) & UPDATE row (+24h TTL)
    Note over MCP,D1: Current gap: omits baseSpec & keeps old snapshot_json when state_json omitted
  end

  User->>Page: Tap https://aiwidgetmaker.app/open/{id}
  alt App installed (Universal Link via AASA)
    Page->>App: Open aiwidgetmaker://import?id={id}
    App->>D1: GET /v1/imports/{id}
    D1-->>App: {id, title, spec, state, expiresAt}
    App->>App: Decode WidgetSpec + reconcile WidgetState -> save to AppGroupStore
  else App not installed
    Page-->>User: Standalone interactive S/M/L web preview + App Store CTA
  end
```

### Flow D — WidgetKit Timeline Refresh & Home Screen Taps

Describes how widgets render, refresh, and respond to interactive taps inside the iOS WidgetKit extension without launching the main app.

```mermaid
flowchart TD
  START["WidgetKit requests timeline()"] --> LOAD["Load WidgetSpec & WidgetState from AppGroupStore"]
  LOAD --> GUARD{"TimelineGuardrail.decide()"}
  GUARD -->|"pauseAfter7DaysInactive && idle > 7d"| PAUSE["Set lastError = 'Paused after 7d inactive' & policy: .never"]
  GUARD -->|"!spec.hasLiveSources or cadence == .manual"| MANUAL["No fetch · policy: .never (Current gap: no local-midnight rollover)"]
  GUARD -->|"uses health && healthLocked"| LOCKED["Skip fetch · policy: .after(+30 min)"]
  GUARD -->|"fetchLocal"| REFRESH["WidgetDataRefresher.refresh(spec, state, isWidgetExtension: true)"]

  REFRESH --> SOURCES["Fetch Calendar / Reminders / Health / Weather / REST / RSS / MCP / Shortcut"]
  SOURCES --> COERCE["Extract JSONPath/fields & coerce to declared StateType"]
  COERCE --> MEDIA["WidgetMediaCache.prefetchMedia() for image/mapSnapshot"]
  MEDIA --> SAVE_T["AppGroupStore.saveState() (file-locked + monotonic revision)"]
  SAVE_T --> POLICY["Reload policy: 15m / 30m / 1h / 24h / manual"]
  PAUSE --> RENDER["DeclarativeWidgetView(spec, state, family)"]
  MANUAL --> RENDER
  LOCKED --> RENDER
  POLICY --> RENDER

  RENDER --> TAP["User taps interactive control on Home Screen"]
  TAP --> INTENT["AppIntent.perform()"]
  INTENT -->|"Increment / Undo"| INC["IncrementCounterIntent / UndoCounterIntent"]
  INTENT -->|"Checklist"| CHK["ToggleChecklistItemIntent"]
  INTENT -->|"Flag / Choice"| FC["ToggleFlagIntent / CycleStateIntent / SetStateIntent"]
  INTENT -->|"Refresh"| REF["RefreshWidgetDataIntent"]
  INTENT -->|"ConfirmWrite"| CWR["ConfirmWriteActionIntent"]

  INC --> MUTATE["AppGroupStore.applyWidgetAction() -> WidgetRuntime.applyAction()"]
  CHK --> MUTATE
  FC --> MUTATE
  MUTATE --> RELOAD["WidgetCenter.reloadAllTimelines()"]
  REF --> REFRESH
  CWR --> GATE["ConfirmWriteGate (5-second tap-again safeguard)"]
  GATE --> RELOAD
```

#### `ConfirmWriteActionIntent` Safety State Machine

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> AwaitingSecondTap: First tap on confirmWrite button
  AwaitingSecondTap --> AwaitingSecondTap: More than 5 seconds elapsed (reset timer)
  AwaitingSecondTap --> Expired: 5 seconds pass without second tap
  Expired --> Idle
  AwaitingSecondTap --> GuardCheck: Second tap within 5 seconds
  GuardCheck --> BlockedReadOnly: custom.readOnly && mutating tool name
  GuardCheck --> ExecuteMCP: Remote MCP tool call (8s timeout)
  ExecuteMCP --> Done: HTTP/RPC success ("Done · tool")
  ExecuteMCP --> Failed: Error/timeout ("Failed · tool")
  BlockedReadOnly --> Idle: Save lastError status & reload timeline
  Done --> Idle: Save lastError status & reload timeline
  Failed --> Idle: Save lastError status & reload timeline
```

---

## 3. Widget Engine v2 Schema Reference (`format: 2`)

Canonical Zod definitions live in `BackendProxy/src/engine/schema/` and are mirrored 1-to-1 in Swift inside `SharedKit/Sources/SharedKit/Models/`.

```mermaid
classDiagram
  class Spec {
    +number format = 2
    +string id
    +string title
    +Family family
    +Style style
    +StateDecl[] state
    +DerivedDecl[] derived
    +SourceDecl[] sources
    +Layout layout
    +Accessory accessory
  }
  class Style {
    +ThemeToken theme
    +ThemeToken gradientTo
    +GradientDirection gradientDirection
    +ColorToken accent
    +FontToken font
    +CustomPalette custom
    +BorderStyle border
    +PatternToken pattern
    +TypeScale typeScale
  }
  class StateDecl {
    +string key
    +StateType type
    +any initial
    +StateFrom from
  }
  class DerivedDecl {
    +string key
    +Expr expr
  }
  class SourceDecl {
    +string id
    +string kind
    +SourceParam[] params
    +RefreshCadence refresh
  }
  class Layout {
    +Shell shell
    +LayoutSlots slots
  }
  class WidgetNode {
    +string type
    +Family[] showIn
  }
  class WidgetAction {
    +string type
  }
  class Accessory {
    +string title
    +string subtitle
    +IconName icon
  }

  Spec "1" *-- "1" Style
  Spec "1" *-- "0..24" StateDecl
  Spec "1" *-- "0..12" DerivedDecl
  Spec "1" *-- "0..4" SourceDecl
  Spec "1" *-- "1" Layout
  Spec "1" *-- "0..1" Accessory
  Layout "1" *-- "1..5" WidgetNode : slots
  WidgetNode "1" o-- "0..16" WidgetNode : children
  WidgetNode "0..1" *-- "0..1" WidgetAction : action
```

### Top-Level Spec & Hard Limits

| Field | Required | Type / Constraint | Notes |
| --- | --- | --- | --- |
| `format` | Yes | Literal `2` | Distinguishes Engine v2 from legacy v1 (`schemaVersion: 1`). |
| `id` | No | `^[a-z][a-z0-9-]{2,47}$` | Assigned or pinned by server compiler on build/edit. |
| `title` | Yes | `string` (1..32 chars) | Widget display title. |
| `family` | Yes | `"small" \| "medium" \| "large"` | Target layout size (`small` ~158x158, `medium` ~338x158, `large` ~338x345). |
| `style` | Yes | `Style` | Theme, gradient, accent, font, custom hex palette, border, pattern. |
| `state` | Yes | `StateDecl[]` (max **24**) | Single place where all widget data lives. |
| `derived` | No | `DerivedDecl[]` (max **12**) | Acyclic computed expressions evaluated reactively in topological order. |
| `sources` | No | `SourceDecl[]` (max **4**) | Optional live data sources. Empty `[]` for manual widgets. |
| `layout` | Yes | `{ shell, slots }` | Discriminated union on `shell`. |
| `accessory` | No | `Accessory` | Optional iOS Lock Screen summary (ignored on Android). |

**Payload & Runtime Bounds:** `MAX_SPEC_BYTES = 24,000` · `MAX_SNAPSHOT_BYTES = 16,000` · `MAX_MCP_BODY_BYTES = 40,000` · `MAX_EXPR_DEPTH = 6` · `MAX_UNDO = 20` · `KEY_PATTERN = ^[a-zA-Z][a-zA-Z0-9_]{0,31}$`.

### Design Tokens & Media Registries

| Token Group | Values |
| --- | --- |
| `theme` (12) | `adaptive`, `obsidian`, `slate`, `cream`, `cobalt`, `berry`, `lime`, `teal`, `sky`, `amber`, `plum`, `emerald` |
| `color` (17) | `ink`, `muted`, `accent`, `blue`, `indigo`, `purple`, `pink`, `coral`, `red`, `orange`, `amber`, `yellow`, `lime`, `green`, `mint`, `teal`, `cyan` |
| `font` (11) | `system`, `rounded`, `serif`, `mono`, `geometric`, `humanist`, `grotesk`, `editorial`, `typewriter`, `engraved`, `elegant` (mapped in `shared/fonts.json`) |
| `gradientDirection` (4) | `vertical`, `diagonal`, `horizontal`, `radial` |
| `border` (5) | `none`, `thin`, `bold`, `inset`, `glow` |
| `pattern` (4) | `none`, `dots`, `grid`, `stripes` |
| `typeScale` (2) | `normal`, `large` |
| `custom` palette | `{ bg?: "#RRGGBB", bgEnd?: "#RRGGBB", ink?: "#RRGGBB" }` |
| `text.style` (5) | `caption`, `kicker`, `body`, `headline`, `metric` |
| `actionButton.tone` (4) | `whitePill`, `primary`, `subtle`, `undoPill` |
| `gauge.style` (2) | `arc`, `linear` |
| `relativeDate.style` (3) | `relative`, `timer`, `offset` |
| `image.fit` (2) | `fill`, `fit` |
| `stack.align` (3) | `leading`, `center`, `trailing` (horizontal/cross-axis only) |
| `refresh` (5) | `15min`, `30min`, `hourly`, `daily`, `manual` |
| Semantic `icons` | **276** cross-platform icon names in `shared/icons.json` (mapped to SF Symbols on iOS and Material Symbols on Android/Web). Raw SF Symbol strings are rejected. |

### Typed State Declarations (8 Kinds)

Every state declaration has `{ key, type, initial, from? }`, where optional `from: { source, field }` binds the state value to a live source declared in `spec.sources`. Keys must be unique across `state` and `derived` combined.

| Type | Extra Fields | `initial` Constraint | Typical Usage |
| --- | --- | --- | --- |
| `number` | `min?`, `max?` | Finite number | Counters, scores, hydration ml, temperatures, coordinates |
| `text` | — | String (<= 200 chars) | Titles, URLs, labels, weather conditions |
| `flag` | — | Boolean | Live/paused toggles, boolean status flags |
| `choice` | `options` (2..6 unique, 1..20 chars) | Must be in `options` | Mode pickers, rounds, categories, taste profiles |
| `date` | — | ISO-8601 string or `null` | Countdowns, next meeting timestamp, due dates |
| `list` | — | `string[]` (max 20, each <= 120 chars) | Bullet lists, chart bar labels, event titles |
| `series` | — | `number[]` (max 60 finite numbers) | `barChart`, `sparkline`, `heatmap`, `highlightedDays` |
| `checklist` | — | `{ label (1..40c), done: bool }[]` (1..12 items) | Interactive checkable task/reminder lists |

### Expression Operators (20 Ops) & Interpolation

Expressions are used in `spec.derived[].expr` and `when.condition`. Operands are written directly (no `$expr` / `$bind` wrappers): `number | string | boolean | null | { ref: "key" } | { op, args }`.

| Operator | Arity | Operand Types | Return Type | Notes |
| --- | --- | --- | --- | --- |
| `add`, `mul`, `min`, `max` | 1..6 | `number` | `number` | Returns `null` if any operand is non-numeric. |
| `sub` | 2 | `number` | `number` | `a - b` |
| `div` | 2 | `number` | `number` | Returns `0` when divisor is `0` at runtime. |
| `round` | 1..2 | `number` | `number` | Optional decimals clamped to `0..6`. |
| `concat` | 1..6 | Any | `text` | Stringifies operands (`checklist -> done/total`, `bool -> "true"/"false"`). |
| `coalesce` | 1..6 | Any | First non-empty | Empty string, `null`, and empty arrays are skipped. |
| `if` | 3 | `[flag, any, any]` | Chosen branch | Short-circuit evaluation. |
| `length` | 1 | `list \| series \| checklist \| text` | `number` | Element/character count (returns `0` for other types). |
| `countDone` | 1 | `checklist` | `number` | Counts items with `done === true`. |
| `eq` | 2 | Any | `flag` | Strict equality comparison. |
| `gte`, `lte` | 2 | `number` | `flag` | Numeric comparisons. |
| `and`, `or` | 2..6 | `flag` | `flag` | Logical boolean ops. |
| `not` | 1 | `flag` | `flag` | `val !== true`. |
| `exists` | 1 | Any | `flag` | Non-null, non-empty string/array check. |
| `daysUntil` | 1 | `date \| text` | `number` | Signed day delta using **UTC day floors** (current behavior; see §8). |

**Placeholder Interpolation (`{key}`):** Used inside `text.content`, `badge.label`, `progressBar.label`, `gauge.label`, `actionButton.label`, `stepper.label`, `image.url`, `qrCode.content`, `openURL.url`, and `accessory.{title,subtitle}`:
- Known `null` / `undefined` → `"—"`
- `number` → integer or up to 2 trimmed decimals (`formatRuntimeNumber`)
- `flag` → `"On"` / `"Off"`
- `date` (or ISO-8601 string) → `"Mon D"` (UTC)
- `checklist` → `"done/total"`
- `list` / `series` → comma-separated string
- Unknown `{token}` → left literal in string (but rejected by compiler when checked)

### Layout Shells (6) & Named Slots (5)

| Shell | Slot Placement | Rules |
| --- | --- | --- |
| `heroMetric` | `header` + bold `primary` (side-by-side `secondary` or `actions` on Medium) + `footer` | General KPI / tracker layout |
| `splitRing` | Left column (`header`, `primary`, `actions`) + right column `secondary` ring on Medium | Best for progress rings & gauges |
| `chartCard` | `header` + `primary` metric (inline `actions` on Medium) above `secondary` chart | Best for bar/sparkline/heatmap cards |
| `checklistCard` | Compact bento checklist card with optional `dotMatrix` secondary | Best for checklists / daily tasks |
| `countdownHero` | Centered hero countdown/date `primary` with optional `secondary` & `actions` | Best for event/trip countdowns |
| `stack` | Free-form node tree placed exclusively inside `slots.primary` | **Compiler error** if `header`, `secondary`, `actions`, or `footer` are present |

Every node accepts optional `showIn: Array<"small" | "medium" | "large">` to hide or show branches per family.

### UI AST Node Catalog (34 Types)

| Category | Count | Nodes & Key Properties |
| --- | --- | --- |
| **Containers** | 6 | `vStack` (`spacing?`, `align?`, `surface?`, `children[<=16]`), `hStack` (`spacing?`, `surface?`, `children[<=16]`), `zStack` (`align?`, `surface?`, `children[<=12]`), `grid` (`columns: 1..4`, `spacing?`, `children[<=16]`), `spacer`, `divider` |
| **Media** | 4 | `icon` (`name`, `size?: 10..64`, `color?`, `chip?`), `image` (`url` HTTPS/`{key}`, `width?`, `height?`, `cornerRadius?`, `fit?`, `circular?`, `fallbackIcon?`), `qrCode` (`content`, `size?: 36..220`, `color?`), `mapSnapshot` (`latitude`, `longitude` literal or `{ref}`, `label?`, `width?`, `height?`, `cornerRadius?`) |
| **Text & Lists** | 4 | `text` (`content`, `style`, `maxLines?: 1..6`, `color?`), `badge` (`label`, `color`), `deltaBadge` (`value`, `suffix?`, `positiveColor?`, `negativeColor?`), `bulletList` (`items` list key, `fallback?[]`) |
| **Progress** | 5 | `dotMatrix` (`dots: 1..20`, `value`, `goal`, `color?`), `progressBar` (`value`, `goal`, `label?`, `color?`), `progressRing` (`value`, `goal`, `unit?`, `color?`), `activityRings` (`rings[1..3]`, `size?: 36..140`), `gauge` (`value`, `min?`, `max`, `label?`, `unit?`, `style?`, `color?`) |
| **Charts** | 4 | `barChart` (`values` series, `labels?` list, `maxBars?: 2..14`, `color?`, `highlightColor?`, `barColors?`), `sparkline` (`values` series, `color?`, `filled?`, `height?: 16..120`), `heatmap` (`values` series, `columns: 3..14`, `color?`, `maxIntensity?`), `stackedBar` (`segments[2..6]`, `height?: 6..28`, `legend?`) |
| **Calendar & Dates** | 3 | `weekStrip` (`highlightedDays?` series of 1..31, `color?`), `miniCalendar` (`highlightedDays?` series, `color?`), `relativeDate` (`date` key, `style?`, `fallback?`, `color?`) |
| **Interactive** | 7 | `scoreGrid` (`left`, `right` score tiles with actions), `checklist` (`items` checklist key, `checkedColor?`), `actionButton` (`label 1..28c`, `tone?`, `color?`, `action`), `toggleButton` (`label`, `value` flag, `onLabel?`, `offLabel?`, `onColor?`, `offColor?`, `icon?`), `stepper` (`value` number, `label?`, `step > 0`, `unit?`, `color?`), `quickAddRow` (`value` number, `amounts[2..4]` non-zero, `unit?`, `color?`), `statePicker` (`value` choice, `color?`) |
| **Conditional** | 1 | `when` (`condition` boolean expr, `show` node, `otherwise?` node) |

### Interactive Actions (10 Types) & Undo Stack

| Action | Fields | Runtime Behavior |
| --- | --- | --- |
| `increment` | `key`, `step (!= 0)`, `wrap?` | Adds `step` to numeric state; wraps `[min, max]` if `wrap: true`, else clamps. Pushes undo. |
| `toggleItem` | `key`, `index (>= 0)` | Flips `done` on checklist item at `index`. Pushes undo. |
| `toggleFlag` | `key` | Flips boolean flag state. Pushes undo. |
| `cycle` | `key` | Advances choice state to next option modulo `options.length`. Pushes undo. |
| `set` | `key`, `value` | Sets choice state to target option (validated against `options`). Pushes undo. |
| `undo` | — | Pops the last `{ key, previous }` entry from `state.undo` (FIFO cap of **20** entries). |
| `openURL` | `url` (HTTPS or `{key}`) | Deep-links out to external HTTPS URL (supports placeholder interpolation). |
| `refresh` | — | Triggers `WidgetDataRefresher.refresh()`. **Requires non-empty `spec.sources`.** |
| `askAI` | — | Opens the widget in the app's AI editor. |
| `confirmWrite` | `source`, `write`, `args?[]` | 5-second tap-again write tool execution on a live source (currently Remote MCP only). |

### Lock Screen Accessory Summary

Optional `accessory: { title (1..40c), subtitle? (<=40c), icon? }` renders read-only summaries on iOS `.accessoryCircular`, `.accessoryRectangular`, and `.accessoryInline` families. Both `title` and `subtitle` support `{key}` interpolation.

### Canonical Example (`format: 2`)

Taken directly from `VALID_FIXTURES` (`02-hydration-splitring` in `BackendProxy/src/engine/export/fixtures.ts`):

```json
{
  "format": 2,
  "id": "w-water-v2",
  "title": "Daily Hydration",
  "family": "medium",
  "style": {
    "theme": "emerald",
    "gradientTo": "teal",
    "gradientDirection": "vertical",
    "accent": "mint",
    "font": "rounded"
  },
  "state": [
    { "key": "ml", "type": "number", "initial": 1250, "min": 0, "max": 4000 },
    { "key": "goal", "type": "number", "initial": 2000, "min": 100, "max": 6000 }
  ],
  "derived": [
    {
      "key": "remaining",
      "expr": { "op": "max", "args": [0, { "op": "sub", "args": [{ "ref": "goal" }, { "ref": "ml" }] }] }
    },
    {
      "key": "statusText",
      "expr": {
        "op": "if",
        "args": [
          { "op": "gte", "args": [{ "ref": "ml" }, { "ref": "goal" }] },
          "Goal reached!",
          { "op": "concat", "args": [{ "ref": "remaining" }, " ml left"] }
        ]
      }
    }
  ],
  "sources": [],
  "layout": {
    "shell": "splitRing",
    "slots": {
      "header": {
        "type": "hStack",
        "spacing": 6,
        "children": [
          { "type": "icon", "name": "drop", "size": 13, "color": "mint", "chip": true },
          { "type": "text", "content": "HYDRATION", "style": "kicker", "color": "mint" },
          { "type": "spacer" },
          { "type": "actionButton", "label": "Undo", "tone": "undoPill", "action": { "type": "undo" } }
        ]
      },
      "primary": {
        "type": "vStack",
        "spacing": 2,
        "align": "leading",
        "children": [
          { "type": "text", "content": "{ml} ml", "style": "metric", "maxLines": 1 },
          { "type": "text", "content": "{statusText}", "style": "caption", "color": "muted", "maxLines": 1 }
        ]
      },
      "secondary": { "type": "progressRing", "value": "ml", "goal": "goal", "unit": "ml", "color": "mint" },
      "actions": { "type": "quickAddRow", "value": "ml", "amounts": [250, 500], "unit": "ml", "color": "mint" }
    }
  },
  "accessory": { "title": "{ml} ml", "subtitle": "{remaining} left", "icon": "drop" }
}
```

---

## 4. 9-Stage Deterministic Compiler Pipeline

Implemented in `BackendProxy/src/engine/compile/index.ts`. Every hosted build, BYOK relay turn, `/v1/compile` call, and MCP `create_widget` / `update_widget` call flows through this exact pipeline.

```mermaid
flowchart LR
  IN["Raw string or object"] --> S1["1. parseRawInput (strip fences, balance JSON)"]
  S1 --> S2["2. cleanupSpecObject (lossless nulls, enums, numbers)"]
  S2 --> S3["3. SpecSchema.safeParse (Zod structural check)"]
  S3 --> S4["4. checkExpressions (cycles, arity, depth<=6, types)"]
  S4 --> S5["5. buildSymbolTable (unique keys, choices, max>min)"]
  S5 --> S6["6. checkReferences (sources, nodes, placeholders, actions)"]
  S6 --> S7["7. checkCapabilities (manifests, URLs, icons, dead controls)"]
  S7 --> S8["8. checkLayoutFit (height budget, small rules, contrast)"]
  S8 --> GATE{"Any errors?"}
  GATE -->|"Yes"| ERR["ok: false + CompileError[] (path, code, message, hint)"]
  GATE -->|"No"| S9["9. applyEditInvariants + initialState()"]
  S9 --> OK["ok: true + {spec, state, notice, designBrief, warnings}"]
```

### Stage Summary

| Stage | File | Key Checks & Behavior |
| --- | --- | --- |
| 1. `parseRawInput` | `compile/parse.ts` | Strips Markdown code fences, extracts first balanced `{...}` object, unwraps `{ designBrief, notice, spec }` envelope or bare `format: 2` spec. |
| 2. `cleanupSpecObject` | `compile/cleanup.ts` | Lossless only: drops `null` optional fields (keeping `date.initial` & `expr` args), trims strings (preserving whitespace in `expr` literals), canonicalizes enum casing, coerces numeric strings on known numeric fields, prepends `#` to bare 6-digit hex palette values. |
| 3. `SpecSchema.safeParse` | `schema/spec.ts` | Strict Zod validation of top-level fields, state unions, node unions, action unions, and string/array caps. |
| 4. `checkExpressions` | `compile/expressions.ts` | DFS cycle detection on `derived[]`, exact arity table, `MAX_EXPR_DEPTH = 6`, type inference for `derived` and `when.condition`. |
| 5. `buildSymbolTable` | `compile/references.ts` | Ensures unique keys across `state + derived`, validates `choice.initial` in `options`, unique `options`, and `number.max > number.min`. |
| 6. `checkReferences` | `compile/references.ts` | Validates unique `sources[].id`, `state.from.source`, node key refs & types, `{placeholder}` refs, `when.condition` refs, `mapSnapshot` lat/lon bounds, action targets & `toggleItem.index`. *(Gap: does not call `checkExprRefs` on `derived[]`; see §8.)* |
| 7. `checkCapabilities` | `compile/capabilities.ts` | Matches `sources[].kind` against manifests + `capabilities.custom`, enforces calendar/reminders prompt guard, validates `state.from.field` names & types, checks HTTPS URLs, validates `ICON_NAME_SET`, requires non-empty `sources` for `refresh`, and blocks dead controls + orphan `undo`. *(Gap: does not validate `src.params`.)* |
| 8. `checkLayoutFit` | `compile/layoutFit.ts` | Enforces `stack` slot-only rule, estimates total height against family budget (+4pt tolerance), rejects forbidden `small` nodes (`checklist`, `quickAddRow`, `bulletList`, labeled `stepper`, `barChart > 5` bars, `> 9` nodes), emits warnings for `large_sparse`, `redundant_progress`, `quickAddRow > 3`, and `low_contrast`. *(Gap: checks only `spec.family`, not `showIn` alternate families.)* |
| 9. `applyEditInvariants` | `compile/editInvariants.ts` | Generates `w-<hex>` ID on build if missing; in `edit` mode with `baseSpec`, pins `id` and pins `family` unless the prompt requests a resize. Synthesizes typed initial `WidgetState`. |

### WidgetKit Reference Height Budgets (`layoutFit.ts`)

| Family | Reference Frame | Vertical Padding | Content Height Budget | Hard Tolerance |
| --- | --- | --- | --- | --- |
| `small` | 158 × 158 pt | 14 pt × 2 = 28 pt | **130 pt** | +4 pt (max ~134 pt); max 9 non-spacer/divider nodes |
| `medium` | 338 × 158 pt | 16 pt × 2 = 32 pt | **126 pt** | +4 pt (max ~130 pt); `activityRings.size <= 90` |
| `large` | 338 × 345 pt | 16 pt × 2 = 32 pt | **313 pt** | +4 pt (max ~317 pt) |

---

## 5. Data Sources, Permissions & Storage LLD

### Built-In Source Manifests (`BackendProxy/src/sources/manifests/`)

| Kind | Runs On | Platforms | Permission | Params | Fields (`name: type`) | Refresh (`min / default`) | Writes | iOS `FeatureFlags` Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `calendar` | `device` | `ios`, `android` | `calendar` | `[]` | `eventCount:number`, `meetingTitle:text`, `meetingTime:text`, `meetingLocation:text`, `inMinutes:text`, `meetingTimestamp:date`, `eventTitles:list`, `headline:text`, `kicker:text`, `bullets:list` | `15min / 15min` | `[]` | `calendarAndReminders = true` |
| `reminders` | `device` | `ios` | `reminders` | `[]` | `reminderCount:number`, `reminderTitles:list`, `reminders:checklist` | `15min / 30min` | `[]` | `calendarAndReminders = true` |
| `health` | `device` | `ios`, `android` | `health` | `[]` | `steps:number`, `activeKcal:number`, `stepGoal:number`, `stepGoalPct:number`, `stepsLabel:text`, `kcalLabel:text`, `headline:text`, `kicker:text`, `bullets:list` | `15min / 30min` | `[]` | **`healthKit = false`** (flag-off on iOS!) |
| `weather` | `server` | `ios`, `android` | `location-coarse` | `place:text` (default `"device"`) | `tempC:number`, `tempF:number`, `windMph:number`, `precipProb:number`, `uvIndex:number`, `condition:text`, `tempLabel:text`, `tempCLabel:text`, `windLabel:text`, `precipLabel:text`, `summaryLine:text`, `bestHourLabel:text`, `hourlyTemps:series`, `hourlyLabels:list`, `headline:text`, `kicker:text` | `15min / hourly` | `[]` | `serverWeather = true`, `locationWeather = false` |

### Custom Source Adapters (`SharedKit/Data/WidgetDataRefresher.swift`)

Enabled via `FeatureFlags.remoteDataSourcesAndMCP = true`. All configured external sources are mirrored into `sources-index.json` so the WidgetKit extension can refresh them without loading SwiftData.

| Adapter Kind | Transport / Auth | Extraction Strategy |
| --- | --- | --- |
| `REST API` | HTTPS (`GET`/configured method), optional auth header & secret query params from Keychain | User-confirmed `CustomSourceFieldMapping` JSONPath, falling back to `JSONPathExtractor` |
| `RSS Feed` | HTTPS fetch + `RSSFeedParser` | Mapped feed fields (`title`, `items`, etc.) |
| `Remote MCP` | Streamable HTTP (`StreamableMCPClient`, 8s timeout in extension / 12s in app) + optional Bearer token in Keychain | Calls configured read tool(s); extracts field via JSONPath or raw `"$"` text; honors `readOnly` guard on `confirmWrite` |
| `Apple Shortcut` | On-device App Intent push (`PushShortcutDataIntent`) | Reads `snapshots/shortcut-<sourceId>.json` from App Group container |

Value coercion runs at the end of `refresh()` (e.g., `number <-> numeric text`, `list -> checklist` truncated to 12 items). Remote images and `mapSnapshot` tiles are prefetched into `images/<sha256-prefix>.img`.

### Persistence Architecture

#### Cloudflare D1 (`aiwidgetmaker-db`)

| Table | Purpose | Key Columns & TTL |
| --- | --- | --- |
| `accounts` & `identities` (plus legacy `users`) | Platform-neutral user accounts & credit balances | `id`, `credits`, `starter_granted`, `(provider, subject)` |
| `credit_purchases` (plus legacy `iap_transactions`) | Idempotent IAP ledger | `store`, `transaction_id`, `account_id`, `product_id`, `credits_added` |
| `widget_imports` | Temporary MCP & share links | `id`, `edit_token_hash` (SHA-256), `title`, `spec_json`, `snapshot_json`, `expires_at` (24h TTL, lazily pruned on 5% of writes) |
| `generation_sessions` | Multi-turn BYOK relay state | `id`, `user_hash`, `provider`, `model`, `prompt`, `base_spec_json`, `capabilities_json`, `attempt`, `schema_fallback`, `expires_at` (10m TTL) |
| `ai_prompt_cache` | Exact/normalized prompt cache (v1 legacy execute route) | `prompt_hash`, `response_json`, `model`, `hit_count` |
| `ai_generation_logs` | Observability & analytics (BYOK redacted) | `session_id`, `engine`, `mode`, `model`, `attempt`, `format`, `error_codes`, `error_text`, `latency_ms` |
| `templates` | Catalog served via edge-cached `/v1/templates` and `/v2/templates` | `id`, `title`, `category`, `spec_json`, `sort_order`, `is_active` |

#### iOS App Group Container (`group.app.aiwidgetmaker.shared`)

| Path | Contents & Concurrency |
| --- | --- |
| `widgets-index.json` | Ordered index (`id`, `title`, `subtitle`, `showInWidgetPicker`) for WidgetKit configuration picker |
| `sources-index.json` | Mirror of `SharedDataSourceConfig[]` (no secrets; tokens stay in Keychain as `source.secret.<id>`) |
| `snapshots/<id>-spec.json` | Canonical `WidgetSpec` (`format: 2`) |
| `snapshots/<id>-v2-state.json` | `WidgetState` (`revision`, `updatedAt`, `lastError`, `values`, `undo[<=20]`) — **file-locked + monotonic `revision` guard** prevents stale writes |
| `snapshots/shortcut-<sourceId>.json` | Latest JSON pushed by Apple Shortcuts |
| `images/<sha256-16hex>.img` | Cached remote images & map snapshots |

*(On unsigned Simulator builds without the App Group entitlement, `AppGroupStore` falls back cleanly to `Documents/AIWidgetMakerShared/`.)*

---

## 6. Cross-Platform Runtime Parity & Preview Pipeline

| Layer | Canonical Source | Mirrors / Build Outputs |
| --- | --- | --- |
| **Schema & Tokens** | `BackendProxy/src/engine/schema/*.ts`, `shared/icons.json`, `shared/fonts.json`, `BackendProxy/src/themes.ts` | `SharedKit/Sources/SharedKit/Models/*.swift`, `SharedKit/Sources/SharedKit/Resources/{icons,fonts}.json`, `android/shared-kit/` |
| **Expression & Action Runtime** | `BackendProxy/src/engine/runtime/{types,evaluate,interpolate,actions}.ts` | `SharedKit/Sources/SharedKit/Models/WidgetState.swift` (verified via `EngineV2ConformanceTests.swift` + `BackendProxy/test/engine`) |
| **Native UI Rendering** | `SharedKit/Sources/SharedKit/Rendering/DeclarativeWidgetView.swift` (+ `Widget{Calendar,Chart,Interactive,MediaAndText}Nodes.swift`) | `AIWidgetMakerWidgets` (same SwiftUI view inside WidgetKit) |
| **Web & MCP Preview** | `BackendProxy/preview-src/{renderer.js,widget-engine.js,preview.css,widget.css}` | Minified into `BackendProxy/src/previewAssets.ts` via `bun run scripts/minify-preview.ts`, served inline at `ui://ai-widget-maker/preview.html` and `/open/<id>` |
| **Preview v1 → v2 Bridge** | `BackendProxy/src/engine/convertV1.ts` | Used by `buildPreviewV2FromV1()` in `mcp.ts` so legacy v1 links still preview on the v2 web engine |

---

## 7. Cloudflare Worker HTTP & MCP Endpoint Reference

| Method | Path | Auth | Handler / Purpose |
| --- | --- | --- | --- |
| `GET` | `/health` | Public | Service health, gateway ID, active models, guardrails, `engineFormat: 2` |
| `GET` | `/.well-known/apple-app-site-association` | Public | iOS Universal Links manifest for `/open/*` (`8D4TS9AD59.app.aiwidgetmaker`) |
| `GET` | `/.well-known/openai-apps-challenge` | Public | OpenAI domain verification challenge token |
| `GET/POST` | `/mcp` | Public | Streamable HTTP MCP server (`get_widget_schema`, `get_widget`, `create_widget`, `update_widget` + preview resource) |
| `POST` | `/v1/imports` | Public | Create temporary 24h widget import link |
| `GET` | `/v1/imports/:id` | Public (ID token) | Fetch stored import payload for iOS app (`404`/`410` on missing/expired) |
| `GET` | `/open/:id` | Public | Standalone interactive S/M/L web preview + Universal Link landing page |
| `GET` | `/claude`, `/chatgpt`, `/gemini` | Public | Assistant connector setup redirects |
| `GET` | `/v1/ai/config` | Public (edge-cached) | Providers, 3-tier models, icons, fonts, and source manifests |
| `GET` | `/v1/schema`, `/v1/schema/manifest` | Public (edge-cached) | Draft 2020-12 JSON Schema & runtime capability manifest (v1) |
| `GET` | `/v1/templates`, `/v2/templates` | Public (edge-cached) | Template catalog (v1 & migrated v2 specs) |
| `POST` | `/v1/auth/apple`, `/v1/auth/session` | Public | Sign in with Apple identity token exchange → HS256 session JWT |
| `GET` | `/v1/credits/balance` | Bearer JWT | Return current credit balance |
| `POST` | `/v1/credits/verify-iap` | Bearer JWT | Verify StoreKit 2 JWS & credit pack atomically |
| `DELETE` | `/v1/auth/account` | Bearer JWT | Full account, session, purchase & log deletion |
| `POST` | `/v1/compile` | Bearer JWT | Direct compile endpoint (validation + warnings) |
| `POST` | `/v1/generate` | Bearer JWT | Engine v2 hosted build/edit OR start BYOK relay session |
| `POST` | `/v1/generate/continue` | Bearer JWT | Continue BYOK relay session (compile, repair, or finish) |
| `POST` | `/v1/convert` | Bearer JWT | Convert legacy v1 spec to Engine v2 (`format: 2`) |
| `POST` | `/v1/sources/infer` | Bearer JWT | Infer typed `CustomSourceFieldMapping[]` from sample JSON/payload |
| `GET` | `/v1/data/:kind` | Bearer JWT | Server-backed data adapter (e.g., cached Open-Meteo `weather`) |
| `POST` | `/v1/ai/execute` | Bearer JWT | Legacy v1 hosted execution route (preserved for v1.2 clients) |

---

## 8. Shipped Improvements & Remaining Roadmap

### Shipped (Wave 1 + Generic Visual Engine — Dec 25, 2026, iOS + Worker + Web Preview)
- **Compiler & Validation Trust:**
  - `derived[]` expression refs validated in `references.ts` (`unknown_ref`).
  - `src.params` validated against `manifest.params` (unknown params, types, required params) + read-only `confirmWrite` hints.
  - Strict calendar date checks (`2026-02-30` rejected), `min <= initial <= max`, literal `/ 0` rejected, `< 2`-point static chart series rejected, live-bound empty checklists allowed (`min(0)` with `"All clear"` iOS empty state).
  - All `showIn` alternate families validated in `layoutFit.ts`, row/slot height overflow breakdown (`Remove at least Npt`), WCAG hex contrast checks, and actionable Zod hints.
- **MCP Server (`/mcp`):**
  - `get_widget_schema` publishes live iOS source manifests (`calendar`, `reminders`, `weather`; `health` marked unavailable matching `FeatureFlags.healthKit = false`).
  - `update_widget` preserves `spec.id`, reconciles `state.values` cleanly when `state_json` is omitted, and returns structured `error_code` values (`invalid_edit_token`, `not_found`, etc.); `get_widget` includes layout warnings.
- **Dates, Actions & WidgetKit:**
  - `daysUntil` uses DST-safe **signed local calendar days**; added `abs` and `plural` ops.
  - `AIWidgetTimelineProvider` auto-schedules next **local midnight** reload whenever `spec.needsMidnightRollover` is true (`daysUntil`, `relativeDate`, `weekStrip`, `miniCalendar`).
  - Generalized `set` (`choice|number|text|flag`), added `reset`, `pushSeries`, and atomic `batch` + multi-key `undo` (wired on Home Screen via `RunWidgetActionIntent`).
  - Added `.contentTransition(.numericText())`, fixed `tinted` `containerBackground` in `AIWidgetBundle.swift`, added `.widgetAccentable` on `badgeView`, added `.systemExtraLarge`, and added `date`, `list`, and `sources[].params` editing in `WidgetCustomizerSheet`.
- **Generic Visual Engine (iOS SwiftUI + Web SVG Preview):**
  - `ColorValue` (`ColorToken | #RRGGBB`) everywhere + `style.custom.{bgStops, bgAngle, accent}`.
  - `shape` (`rect|roundedRect|circle|capsule|ellipse|ring`) + guarded SVG `path` (`M/L/H/V/C/S/Q/T/Z`, ≤1,500 chars, ≤6 per widget) parsed via `SVGPathParser`.
  - Container box modifiers (`padding`, `cornerRadius`, `background`, `backgroundEnd`, `backgroundOpacity`, `borderColor`, `borderWidth`, `opacity`, `offsetX`, `offsetY`, tappable `action`) + `zStack` 9-point `anchor`.
  - Per-node `text` overrides (`size`, `weight`, `align`, `uppercase`, `font`, `opacity`, `offsetX`, `offsetY`), `sf:<symbol>` iOS SF Symbols, `Key | number` `goal` operands, `accessory.progress` Lock Screen gauge, and simulated date picker in Web/MCP preview.

### Remaining Future Roadmap
- Built-in EventKit write tool (`reminders.complete`) wired into `ConfirmWriteActionIntent` + `reminders.json`.
- Inline read-only HTTPS `rss`/`json` source support from MCP with user confirmation on import.
- Optional iOS 18 `ControlWidget` (Control Center toggles/counters reusing `WidgetAction`).
