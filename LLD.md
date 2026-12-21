# AIWidgetMaker — Native iOS Low-Level Design (LLD)

> **Purpose of this document:** This is an implementation reference for **AIWidgetMaker** (iOS / SwiftUI / WidgetKit / AppIntents / SwiftData / StoreKit 2). The repository code is the source of truth for current behavior. This document records the widget schema and architecture and calls out features that are implemented but currently disabled by runtime feature flags. It is not a build-from-scratch specification.
>
> **UI reference:** The HTML prototype lives in `htmlUI/index.html`, `htmlUI/styles.css`, and `htmlUI/app.js`. It remains a design reference; current navigation and feature availability are defined by the SwiftUI app and `SharedKit/Models/FeatureFlags.swift`.

---

## Table of Contents

1. [Executive Summary & Non-Negotiable iOS Guardrails](#1-executive-summary--non-negotiable-ios-guardrails)
2. [System Architecture, Targets & Identifiers](#2-system-architecture-targets--identifiers)
3. [Repository Map](#3-repository-map)
4. [Declarative `WidgetSpec` JSON Schema & Swift `Codable` AST](#4-declarative-widgetspec-json-schema--swift-codable-ast)
5. [Data Layer — SwiftData, App Group JSON Snapshots & Keychain](#5-data-layer--swiftdata-app-group-snapshots--keychain)
6. [Networking and AI Routing](#6-networking-and-ai-routing)
7. [WidgetKit Extension and Interactive App Intents](#7-widgetkit-extension-and-interactive-app-intents)
8. [StoreKit 2 Consumable IAP & Credits Accounting](#8-storekit-2-consumable-iap--credits-accounting)
9. [Current UI Structure](#9-current-ui-structure)
10. [Current Guardrails and Project Capabilities](#10-current-guardrails-and-project-capabilities)
11. [Current Tests](#11-current-tests)

---

## 1. Executive Summary & Non-Negotiable iOS Guardrails

**AIWidgetMaker** is an iOS Home Screen widget studio with hosted, BYOK, and local widget-building paths:
- **Credits Mode (Hosted Proxy):** Apple sign-in claims **5 starter credits**. A hosted Studio build or edit costs **1 credit**; hosted AI refreshes also cost 1. StoreKit 2 packs are consumable and there are no subscriptions.
- **BYOK Mode (Free Forever):** Users can store Anthropic, Google Gemini, or OpenAI API keys directly in iOS Keychain and run with `$0` app fee. The OpenAI-compatible custom provider path exists but is currently disabled by a feature flag.
- **Local Mode:** `LocalWidgetCompiler` can create and edit widgets without a network AI call. Interactive counters, checklists, and other local widget actions cost no credits.

### UX Model Summary
- **Four-tab main navigation:** `MainShellView` hosts persistent NavigationStacks for **Studio**, **My Widgets**, **Templates**, and **Settings**. The borderless bottom bar hides while the keyboard is visible or a detail route is pushed.
- **Studio:** Natural language build/edit composer, local widget preview, source and AI-model menus, and per-widget conversation history. Widget actions open settings, customizer, and add-to-home guidance.
- **Appearance:** Follows the OS by default, with `System`, `Light`, and `Dark` options in Settings.

### Runtime Feature Availability

`FeatureFlags.swift` is authoritative. The current configuration enables hosted credits/IAP and Calendar/Reminders. It disables HealthKit, location/weather, in-app REST/RSS/remote MCP sources, custom local LLMs, and JSON import/export. The public backend MCP server and its widget import flow remain independent of the in-app remote-source flag.

### Non-Negotiable iOS Engineering Constraints ("DO NOT VIOLATE")

| Area | Hard Constraint | Required Implementation Rule |
| :--- | :--- | :--- |
| **App Store 2.5.2 (Code Execution)** | Apps and extensions CANNOT download or interpret arbitrary SwiftUI, JS, or native code at runtime. | The LLM outputs strictly typed declarative `WidgetSpec` JSON parsed by `Codable` and rendered ONLY through pre-compiled SwiftUI components in `SharedKit`. Reject any unknown node types. |
| **iPhone Widget Families** | `.systemExtraLarge` (4×6) is **iPadOS / macOS only** — NOT supported on iPhone Home Screens. | WidgetKit target declares `.systemSmall`, `.systemMedium`, `.systemLarge`, `.accessoryCircular`, `.accessoryRectangular`, and `.accessoryInline`; it does not declare `.systemExtraLarge`. |
| **WidgetKit Memory & Timeouts** | Widget extensions are terminated (`SIGKILL`) above **~30 MB RAM** or after slow network calls. | WidgetKit extension NEVER opens SwiftData/SQLite heavyweight graphs or keeps sockets open. It reads lightweight JSON files from App Group `snapshots/<widgetId>.json` and uses `< 8s` stateless HTTP requests. |
| **Refresh Cadences** | WidgetKit controls actual reload timing; fixed `Every 5 min` or `Every 15 min` polling is not guaranteed. | The code supports `autoIOS` (30–60 min), `hourly`, `manualTap` (`.never`), and `whenUnlocked` (30 min checks, for HealthKit). HealthKit is disabled by the current feature flag. |
| **Home Screen Placement** | iOS provides **NO API** for an app to programmatically add/remove/pin a widget on the Home Screen. | Never show a `"Pin to Home Screen"` switch claiming it adds the widget. Use **`Show in Widget Picker`** (`showInWidgetPicker: Bool`) to filter `WidgetConfigQuery` and query `WidgetCenter.shared.getCurrentConfigurations()` read-only for `"Detected on Home Screen"` badge. |
| **Local Ollama on iPhone** | `http://localhost:11434` on iOS points to the iPhone itself, NOT the user's Mac/PC. | If the custom provider feature is enabled, never pre-fill `localhost`; use a reachable tailnet or LAN endpoint. The custom provider and local networking are disabled in the current configuration. |
| **Remote MCP Transport** | Persistent SSE connections are not suitable for WidgetKit background work. | The user-configured MCP client uses stateless JSON-RPC over HTTP POST with a bounded timeout and read-only checks. This in-app source feature is currently disabled. |
| **HealthKit Lock Behavior** | HealthKit data may be inaccessible while the device is locked. | The reader preserves cached data on lock errors; HealthKit and its entitlement are disabled in the current configuration. |
| **Weather Data Costs** | External weather requests have provider-specific limits and costs. | `OpenMeteoClient` is implemented, but location/weather is disabled by the current feature flag. |
| **Privacy & IAP** | Guideline 5.1.2(i) requires explicit consent before sending user/app data to third-party AI APIs. Guideline 3.1.1 requires Apple IAP for digital hosted AI credits. | Block first AI request with `AIConsentSheet` (`aiConsentAccepted == true` required). Use StoreKit 2 **Consumable** products ONLY (no subscription). Never upload Keychain secrets or unlinked OS data. |

---

## 2. System Architecture, Targets & Identifiers

```mermaid
flowchart TD
    User["User (Main iOS App / Home Screen Widget)"]

    subgraph AppTarget["Target 1: AIWidgetMaker (Main App)"]
        UI["SwiftUI Views (Studio / My Widgets / Templates / Settings tabs)"]
        Store["StoreKit 2 Consumables + Ledger Manager"]
        AIRouter["Dual-Mode AI Router (Hosted Proxy or Direct BYOK)"]
        SourceMgr["Enabled native sources (EventKit); other sources gated by FeatureFlags"]
    end

    subgraph SharedPkg["Local Swift Package: SharedKit"]
        AST["WidgetSpec Codable AST + Validator"]
        Renderer["SwiftUI Declarative WidgetRenderer"]
        Keychain["KeychainStore (Shared Access Group)"]
        AppGroupStore["AppGroupFileStore (snapshots/*.json)"]
        Intents["Interactive AppIntents (Counter, Checklist, Tap-Again)"]
    end

    subgraph WidgetTarget["Target 2: AIWidgetMakerWidgets (WidgetKit Extension)"]
        Timeline["AIWidgetTimelineProvider (< 30MB RAM)"]
        Views["WidgetKit EntryView (Small / Medium / Large / Lock)"]
    end

    subgraph External["External Services"]
        HostedProxy["Cloudflare Worker (Apple sign-in, credits, hosted AI)"]
        DirectLLMs["Direct BYOK Providers (Anthropic / Gemini / OpenAI; custom provider gated off)"]
        MCP["Public MCP widget creation and import endpoint"]
        OptionalSources["In-app REST / RSS / MCP sources (feature flag off)"]
    end

    User --> UI
    User --> Intents
    UI --> AIRouter
    UI --> Store
    UI --> SourceMgr
    AppTarget --> SharedPkg
    WidgetTarget --> SharedPkg
    AIRouter --> HostedProxy
    AIRouter --> DirectLLMs
    AppTarget --> MCP
    AppTarget -. "optional, currently disabled" .-> OptionalSources
    Timeline --> AppGroupStore
    Intents --> AppGroupStore
    Timeline --> Views
```

The public MCP endpoint creates short-lived import records for widgets designed in ChatGPT or Claude. It is not a WidgetKit refresh dependency. In-app remote data sources and Open-Meteo are implemented behind disabled feature flags in the current app configuration.

### Target Bundle IDs & Entitlements

| Identifier Type | Exact Value | Notes |
| :--- | :--- | :--- |
| **Main App Bundle ID** | `app.aiwidgetmaker` | Minimum deployment target: **iOS 17.0+** (optimal **iOS 18.0+** / Liquid Glass ready on **iOS 26+**). |
| **Widget Extension Bundle ID** | `app.aiwidgetmaker.widgets` | Embedded inside `AIWidgetMaker.app/PlugIns/`. |
| **App Group ID** | `group.app.aiwidgetmaker.shared` | Enabled on BOTH `AIWidgetMaker` and `AIWidgetMakerWidgets`. |
| **Keychain Access Group** | `$(AppIdentifierPrefix)app.aiwidgetmaker.shared` | Shared across App + WidgetKit extension for PATs and BYOK keys. |
| **URL Scheme** | `aiwidgetmaker://` | Deep links: `aiwidgetmaker://open?widgetId=<id>`, `aiwidgetmaker://ask?widgetId=<id>`, `aiwidgetmaker://link?url=<encoded>`. |

---

## 3. Repository Map

The Xcode project is generated from `project.yml`. The main app and WidgetKit extension both depend on the local `SharedKit` package.

```text
AIWidgetMaker/
├── AIWidgetMaker/                 # iOS app: AppCoordinator, SwiftData, services, and SwiftUI screens
├── AIWidgetMakerWidgets/          # WidgetKit bundle, configurable widget, and timeline provider
├── SharedKit/                     # Widget AST, validator, renderer, App Group store, intents, data readers
├── BackendProxy/                  # Cloudflare Worker, D1 schema/migrations, AI, MCP, imports, templates
├── plugin/                        # MCP connector documentation and submission checklist
├── htmlUI/                        # Interactive web UI prototype
├── AIWidgetMakerTests/            # App and SharedKit unit tests
├── project.yml                    # XcodeGen project definition
├── AIWidgetMaker.xcodeproj/       # Generated Xcode project
├── README.md                      # Setup and current architecture summary
└── LLD.md                         # Widget schema and architecture reference
```

Current app navigation is in `AIWidgetMaker/Views/MainShellView.swift`. Screen files are grouped under `Views/Onboarding`, `Views/Studio`, `Views/WidgetsBoard`, `Views/Gallery`, `Views/Settings`, and `Views/Sheets`. The `Sidebar` view described in the original prototype is not part of the current app.

---

## 4. Declarative `WidgetSpec` JSON Schema & Swift `Codable` AST

Because of App Store Guideline 2.5.2, every widget created or edited by an LLM MUST conform to the `WidgetSpec` AST below. Both the Studio live preview and the WidgetKit extension render `WidgetSpec` + runtime `WidgetSnapshot` using `DeclarativeWidgetView`.

### 4.1 Swift `Codable` Definitions (`SharedKit/Models/WidgetSpec.swift`)

```swift
import Foundation

public struct WidgetSpec: Codable, Equatable, Sendable {
    public var schemaVersion: Int                 // Always 1
    public var id: String                         // UUID string
    public var title: String                      // Max 32 chars
    public var kind: WidgetKind                   // .meeting, .launch, .pickleball, .water, .github, .custom
    public var surfaceTheme: WidgetSurfaceTheme   // .cobalt, .berry, .lime, .adaptive
    public var typographyScale: TypographyScale   // .normal, .large
    public var showProgress: Bool
    public var refreshPolicy: WidgetRefreshPolicy
    public var dataSourceBindings: [WidgetDataBinding]
    public var allowedDomains: [String]           // Hostnames only, e.g. ["meet.google.com"]
    public var confirmWriteActions: Bool          // Tap-again safeguard
    public var allowRoundedLocation: Bool
    public var pauseAfter7DaysInactive: Bool
    public var rootNode: WidgetNode
}

public enum WidgetKind: String, Codable, Sendable {
    case meeting, launch, pickleball, water, github, custom
}

public enum WidgetSurfaceTheme: String, Codable, Sendable {
    case cobalt    // Background #1D4ED8 (Dark Surface #172554), Ink #FFFFFF
    case berry     // Background #9F1239 (Dark Surface #4C0519), Ink #FFFFFF
    case lime      // Background #D9F99D (Dark Surface #1A2E05 / #D9F99D), Ink #1A2E05
    case adaptive  // System Surface (#FFFFFF / #1C1F26), Ink (#0F172A / #F8FAFC)
}

public enum TypographyScale: String, Codable, Sendable {
    case normal, large
}

public enum RefreshMode: String, Codable, Sendable {
    case local     // 0 credits, on-device / deterministic API only
    case aiSummary // 1 credit in Credits mode (0 app fee in BYOK)
}

public enum RefreshCadence: String, Codable, Sendable {
    case autoIOS   // "Auto (iOS)" -> OS-managed ~30-60 min
    case hourly    // "Hourly"     -> 60 min policy
    case manualTap // "Manual / Tap" -> .never unless tapped
    case whenUnlocked // For HealthKit widgets
}

public struct WidgetRefreshPolicy: Codable, Equatable, Sendable {
    public var mode: RefreshMode
    public var cadence: RefreshCadence
}

public struct WidgetDataBinding: Codable, Equatable, Sendable {
    public var sourceType: BindingSourceType      // .local, .eventKit, .healthKit, .openMeteo, .restToken, .remoteMCP
    public var sourceId: String?                  // References DataSourceRecord.id or MCPRecord.id
    public var mcpToolName: String?               // Only used when sourceType == .remoteMCP
    public var readOnly: Bool                     // Must default true
}

public enum BindingSourceType: String, Codable, Sendable {
    case local, eventKit, healthKit, openMeteo, restToken, remoteMCP
}

public indirect enum WidgetNode: Codable, Equatable, Sendable {
    case vStack(spacing: Double?, alignment: String?, children: [WidgetNode])
    case hStack(spacing: Double?, children: [WidgetNode])
    case spacer
    case text(content: String, style: TextStyleToken, maxLines: Int?, bindKey: String?)
    case badge(label: String, tone: ToneToken, bindKey: String?)
    case bulletList(bindKey: String, fallbackItems: [String])
    case dotMatrix(totalDots: Int, completedBindKey: String, totalBindKey: String)
    case progressRing(valueBindKey: String, goalBindKey: String, unitLabel: String)
    case scoreGrid(left: ScoreTileSpec, right: ScoreTileSpec)
    case checklist(itemsBindKey: String)
    case actionButton(label: String, style: ButtonTone, action: WidgetAction)
}

public enum TextStyleToken: String, Codable, Sendable {
    case caption       // 11pt (strict floor >= 11pt)
    case kicker        // 12pt semibold
    case body          // 13pt regular
    case headline      // 20pt bold
    case metric        // 30pt heavy tabularNums
}

public enum ToneToken: String, Codable, Sendable {
    case neutral, accent, green, amber, red, whitePill
}

public enum ButtonTone: String, Codable, Sendable {
    case whitePill, primary, subtle, undoPill
}

public struct ScoreTileSpec: Codable, Equatable, Sendable {
    public var label: String
    public var bindKey: String
    public var action: WidgetAction
}

public enum WidgetAction: Codable, Equatable, Sendable {
    case incrementCounter(counterKey: String, step: Int, maxValue: Int?, wrapToZero: Bool)
    case undoCounter(historyKey: String)
    case toggleChecklistItem(itemsKey: String, itemIndex: Int)
    case openURL(urlTemplate: String, domainHost: String) // Opens via app 1-hop bounce
    case openAskAI(widgetId: String)
    case confirmableWrite(actionId: String, mcpToolName: String, requiresTapAgain: Bool)
}
```

External and stored widget JSON is normalized through `WidgetSpecMigrator` before decoding. Legacy specs that omit `schemaVersion` are promoted to version 1; an explicit unsupported version is rejected until a migration for it exists.

### 4.2 Strict `WidgetSpecValidator` Rules

Run `WidgetSpecValidator.validate(_ spec: WidgetSpec) throws -> WidgetSpec` on **every** LLM response and **every** imported template before saving:
1. **Schema Version:** `schemaVersion == 1` (else throw `ValidationError.unsupportedSchema`).
2. **Depth & Size Caps:** Max AST tree depth = `6`; max total nodes = `40`.
3. **Typography Floor:** No text element may use a font size `< 11pt`. Enforce `.caption >= 11pt`.
4. **Domain Allowlist:** Any `openURL(urlTemplate, domainHost)` must have `https://` scheme (no `javascript:`, `file:`, or raw IP HTTP links unless local LAN explicitly allowed) and `domainHost` MUST be listed in `spec.allowedDomains`.
5. **Write Safeguard:** If `spec.confirmWriteActions == true`, any `.confirmableWrite` must have `requiresTapAgain == true`. Mutating MCP tools are blocked if the bound `MCPRecord.readOnly == true`.
6. **HealthKit Cadence Enforcement:** If any `dataSourceBindings` uses `.healthKit`, force `refreshPolicy.cadence = .whenUnlocked` and `refreshPolicy.mode = .local`.
7. **Deterministic Repair:** If the LLM returns malformed JSON or violates a constraint, run **1 automatic LLM repair prompt** passing the exact error message before surfacing an inline error to the user.

### 4.3 Complete Verbatim JSON Fixtures (4 Canonical Widgets)

#### Fixture A — `Meeting Prep` (`#1D4ED8` Cobalt)

```json
{
  "schemaVersion": 1,
  "id": "w-meeting",
  "title": "Meeting Prep",
  "kind": "meeting",
  "surfaceTheme": "cobalt",
  "typographyScale": "normal",
  "showProgress": true,
  "refreshPolicy": { "mode": "aiSummary", "cadence": "autoIOS" },
  "dataSourceBindings": [{ "sourceType": "eventKit", "sourceId": "ns-cal", "readOnly": true }],
  "allowedDomains": ["meet.google.com"],
  "confirmWriteActions": true,
  "allowRoundedLocation": false,
  "pauseAfter7DaysInactive": true,
  "rootNode": {
    "vStack": {
      "spacing": 6,
      "alignment": "leading",
      "children": [
        {
          "hStack": {
            "spacing": 8,
            "children": [
              { "text": { "content": "In 24m", "style": "kicker", "bindKey": "inMinutes" } },
              { "spacer": {} },
              {
                "actionButton": {
                  "label": "Join",
                  "style": "whitePill",
                  "action": { "openURL": { "urlTemplate": "https://meet.google.com/cedar-room", "domainHost": "meet.google.com" } }
                }
              }
            ]
          }
        },
        { "text": { "content": "Budget review", "style": "headline", "maxLines": 1, "bindKey": "meetingTitle" } },
        { "bulletList": { "bindKey": "bullets", "fallbackItems": ["Bring Q1 numbers", "Decide team offsite", "Cedar + video"] } },
        { "text": { "content": "EventKit + AI · 1 cr/refresh", "style": "caption", "bindKey": "footerMeta" } }
      ]
    }
  }
}
```

#### Fixture B — `Launch Countdown` (`#9F1239` Berry)

```json
{
  "schemaVersion": 1,
  "id": "w-launch",
  "title": "Launch Countdown",
  "kind": "launch",
  "surfaceTheme": "berry",
  "typographyScale": "normal",
  "showProgress": true,
  "refreshPolicy": { "mode": "local", "cadence": "manualTap" },
  "dataSourceBindings": [{ "sourceType": "local", "readOnly": true }],
  "allowedDomains": [],
  "confirmWriteActions": true,
  "allowRoundedLocation": false,
  "pauseAfter7DaysInactive": false,
  "rootNode": {
    "vStack": {
      "spacing": 8,
      "alignment": "leading",
      "children": [
        {
          "hStack": {
            "spacing": 8,
            "children": [
              { "text": { "content": "Thu, Jan 14", "style": "kicker", "bindKey": "dateLabel" } },
              { "spacer": {} },
              { "text": { "content": "2 tasks left", "style": "kicker", "bindKey": "tasksRemainingLabel" } }
            ]
          }
        },
        { "text": { "content": "Launch in 31 days", "style": "headline", "maxLines": 1, "bindKey": "headline" } },
        { "dotMatrix": { "totalDots": 10, "completedBindKey": "completedCount", "totalBindKey": "totalCount" } },
        { "checklist": { "itemsBindKey": "tasks" } }
      ]
    }
  }
}
```

#### Fixture C — `Pickleball Scoreboard` (`#D9F99D` Lime + `#1A2E05` Ink)

```json
{
  "schemaVersion": 1,
  "id": "w-pickleball",
  "title": "Pickleball Scoreboard",
  "kind": "pickleball",
  "surfaceTheme": "lime",
  "typographyScale": "normal",
  "showProgress": true,
  "refreshPolicy": { "mode": "local", "cadence": "manualTap" },
  "dataSourceBindings": [{ "sourceType": "local", "readOnly": true }],
  "allowedDomains": [],
  "confirmWriteActions": true,
  "allowRoundedLocation": false,
  "pauseAfter7DaysInactive": false,
  "rootNode": {
    "vStack": {
      "spacing": 8,
      "alignment": "leading",
      "children": [
        {
          "hStack": {
            "spacing": 8,
            "children": [
              { "text": { "content": "Pickleball · 67% won", "style": "kicker", "bindKey": "winPctLabel" } },
              { "spacer": {} },
              {
                "actionButton": {
                  "label": "Undo",
                  "style": "undoPill",
                  "action": { "undoCounter": { "historyKey": "scoreHistory" } }
                }
              }
            ]
          }
        },
        {
          "scoreGrid": {
            "left": {
              "label": "Wins",
              "bindKey": "wins",
              "action": { "incrementCounter": { "counterKey": "wins", "step": 1, "maxValue": 99, "wrapToZero": false } }
            },
            "right": {
              "label": "Losses",
              "bindKey": "losses",
              "action": { "incrementCounter": { "counterKey": "losses", "step": 1, "maxValue": 99, "wrapToZero": false } }
            }
          }
        }
      ]
    }
  }
}
```

#### Fixture D — `Water Tracker` (Adaptive Surface)

```json
{
  "schemaVersion": 1,
  "id": "w-water",
  "title": "Water Tracker",
  "kind": "water",
  "surfaceTheme": "adaptive",
  "typographyScale": "normal",
  "showProgress": true,
  "refreshPolicy": { "mode": "local", "cadence": "manualTap" },
  "dataSourceBindings": [{ "sourceType": "local", "readOnly": true }],
  "allowedDomains": [],
  "confirmWriteActions": true,
  "allowRoundedLocation": false,
  "pauseAfter7DaysInactive": false,
  "rootNode": {
    "vStack": {
      "spacing": 8,
      "alignment": "leading",
      "children": [
        {
          "hStack": {
            "spacing": 8,
            "children": [
              { "text": { "content": "Water Tracker", "style": "kicker" } },
              { "spacer": {} },
              { "badge": { "label": "Local · 0 cr", "tone": "green" } }
            ]
          }
        },
        {
          "hStack": {
            "spacing": 12,
            "children": [
              { "progressRing": { "valueBindKey": "cups", "goalBindKey": "goal", "unitLabel": "cups" } },
              {
                "vStack": {
                  "spacing": 2,
                  "alignment": "leading",
                  "children": [
                    { "text": { "content": "6 of 8 cups", "style": "headline", "bindKey": "cupsLabel" } },
                    { "text": { "content": "2 cups to goal", "style": "body", "bindKey": "goalSubtitle" } }
                  ]
                }
              },
              { "spacer": {} },
              {
                "actionButton": {
                  "label": "+1",
                  "style": "primary",
                  "action": { "incrementCounter": { "counterKey": "cups", "step": 1, "maxValue": 12, "wrapToZero": true } }
                }
              }
            ]
          }
        }
      ]
    }
  }
}
```

---

## 5. Data Layer — SwiftData, App Group JSON Snapshots & Keychain

### 5.1 Dual-Storage Split (Why SwiftData + App Group JSON Files)
- **Main App (SwiftData):** Stores full `WidgetRecord`, full `ChatMessageRecord` edit histories, `CreditLedgerRecord`, `DataSourceRecord`, and `RemoteMCPRecord` inside the App Group SQLite store (`group.app.aiwidgetmaker.shared/aiwidgetmaker.sqlite`).
- **WidgetKit + AppIntents (Fast JSON Files):** Reading/writing a 1 KB JSON snapshot (`group.app.aiwidgetmaker.shared/snapshots/<widgetId>.json`) uses negligible RAM compared to initializing a full `ModelContainer` inside a 30 MB WidgetKit process. Snapshot reads and read-modify-write operations use a process-shared file lock plus atomic replacement, since the app and WidgetKit extension run in separate processes. Older in-memory snapshots do not replace newer disk snapshots.

### 5.2 SwiftData `@Model` Definitions (`AIWidgetMaker/Data/SwiftDataModels.swift`)

```swift
import Foundation
import SwiftData

@Model
public final class WidgetRecord {
    @Attribute(.unique) public var id: String
    public var title: String
    public var specJSON: Data                 // Encoded WidgetSpec
    public var showInWidgetPicker: Bool       // Controls EntityQuery visibility
    public var lastOpenedAt: Date
    public var createdAt: Date
    public var updatedAt: Date
    @Relationship(deleteRule: .cascade) public var chatMessages: [ChatMessageRecord] = []
}

@Model
public final class ChatMessageRecord {
    @Attribute(.unique) public var id: String
    public var role: String                   // "user" | "assistant" | "system"
    public var messageKind: String            // "standard" | "nocredits" | "escalation"
    public var text: String
    public var embeddedWidgetId: String?
    public var createdAt: Date
    public var widget: WidgetRecord?
}

@Model
public final class CreditLedgerRecord {
    @Attribute(.unique) public var id: String
    public var eventType: String              // "grant" | "purchase" | "build" | "edit" | "refresh" | "ask" | "byok"
    public var title: String
    public var subtitle: String
    public var deltaCredits: Int              // current examples: +5 starter, pack grant, -1 hosted build/refresh, 0 BYOK
    public var createdAt: Date
}

@Model
public final class DataSourceRecord {
    @Attribute(.unique) public var id: String
    public var kind: String                   // "native" | "apiToken" | "restRss"
    public var label: String
    public var endpointURL: String?
    public var authHeader: String?            // e.g. "Authorization: Bearer"
    public var keychainKeyRef: String?        // Keychain key holding secret token
    public var readOnly: Bool
    public var isEnabled: Bool
    public var lastTestSummary: String?
}

@Model
public final class RemoteMCPRecord {
    @Attribute(.unique) public var id: String
    public var label: String
    public var serverURL: String              // Stateless Streamable HTTP URL e.g. "https://mcp.myserver.dev/mcp"
    public var authHeader: String
    public var keychainKeyRef: String
    public var readOnly: Bool                 // Enforces read-only tools only
    public var isEnabled: Bool
    public var discoveredToolsJSON: Data      // [MCPToolDescriptor]
    public var lastTestSummary: String?
}
```

### 5.3 App Group Snapshot Schema (`SharedKit/Sources/SharedKit/Models/WidgetSnapshot.swift`)

`AppGroupStore` stores each widget's Codable spec and runtime snapshot under the App Group container and maintains an index used by `WidgetConfigQuery`. The current snapshot includes a monotonic revision, string and numeric bindings, string and numeric arrays, timestamps, named checklists, undo history, update time, and an optional last error. Old snapshots without a revision decode as revision 0. `numbers` use `Double`, not `Int`. Read `WidgetSnapshot.swift` for the exact coding keys and defaults.

### 5.4 Keychain and App Group Defaults

`KeychainStore` holds provider API keys, the hosted Widget AI session token and user ID, and secrets for configured data sources. The shared App Group defaults hold non-secret app settings such as appearance, AI mode, consent state, onboarding completion, daily call limits, last app-open time, and the local credit balance mirror. The backend remains authoritative for hosted account credits. Source credentials and BYOK keys are not sent to the hosted AI proxy.

`credits.starter_claimed` records the local one-time starter-grant state. The backend grants the current 5-credit starter balance during successful Apple sign-in; there is no standalone `/v1/credits/grant-starter` endpoint.

---

## 6. Networking and AI Routing

### 6.1 AI Service Interface

`AIServiceProtocol` currently exposes two operations: build or edit a widget and summarize a refresh. The build result contains a `WidgetSpec` and may include an initial snapshot or patch. Studio routes requests to `DirectBYOKAIClient`, `HostedCreditsAIClient`, or `LocalWidgetCompiler` based on AI mode, configuration, and offline-only preference.

Hosted builds/edits cost 1 credit. Refresh/ask tier cost is 1 credit, and BYOK/local work costs 0. `CreditCost` in `SharedKit/Sources/SharedKit/Storage/CreditsBudgetTracker.swift` is authoritative.

### 6.2 Widget Output Contract

Both AI clients request declarative widget JSON, decode it into the current Codable models, and validate specs with `WidgetSpecValidator`. The renderer interprets only compiled SwiftUI node types; downloaded source code is never executed. The active system prompt and supported node list are in `AIServiceProtocol.swift`; validation rules are in `WidgetSpecValidator.swift`.

The hosted and direct clients include JSON repair handling where implemented. Current supported node types and optional fields evolve with `WidgetNode` and should be read from `SharedKit/Sources/SharedKit/Models/WidgetNode+Codable.swift` and `WidgetSpec.swift` rather than copied as a second schema here.

### 6.3 Hosted Worker API (`BackendProxy`)

`HostedCreditsAIClient` uses `https://api.aiwidgetmaker.app` by default; App Group default `hostedProxyBaseURL` can override it. The Cloudflare Worker in `BackendProxy/src/index.ts` currently routes:

| Route | Purpose |
|---|---|
| `POST /v1/auth/apple` | Verify Apple identity token, create/find the account, and grant the starter balance once. |
| `GET /v1/credits/balance` | Return the signed-in account balance. |
| `POST /v1/credits/verify-iap` | Verify a StoreKit transaction JWS and credit a consumable pack. |
| `POST /v1/ai/execute` | Run hosted build/edit/refresh work with server-side balance and rate-limit checks. |
| `GET /v1/templates` | Return the hosted template catalog. |
| `POST /v1/imports`, `GET /v1/imports/:id` | Create/read short-lived widget imports for external AI clients. |
| `POST /mcp` | Serve the public Streamable HTTP MCP tools for schema lookup and widget create/get/update. |
| `DELETE /v1/auth/account` | Delete the signed-in hosted account. |

The Worker uses D1 and AI bindings. It stores account and transaction state, template/import data, and bounded AI generation logs/cache entries; do not describe it as a zero-prompt-storage service. Account deletion removes that account's generation logs, and the async log insert checks that the account still exists so a late write cannot recreate them. BYOK requests are sent directly from the device to the selected provider and do not use this proxy. See `BackendProxy/src/index.ts`, `auth.ts`, `ai.ts`, and `mcp.ts` for current request details.

### 6.4 Direct BYOK Providers

`DirectBYOKAIClient` sends requests from the app to the configured provider using the user's Keychain credential. Anthropic, Gemini, and OpenAI are the currently visible provider options. The custom OpenAI-compatible provider path exists in code but is disabled by `FeatureFlags.customLocalLLM` in the current configuration. Provider models are configured in `AIProviderConfig.swift` and the provider settings UI.

### 6.5 MCP

The public backend MCP endpoint is stateless Streamable HTTP at `/mcp`. Its tools include `get_widget_schema`, `get_widget`, `create_widget`, and `update_widget`; create/update produce a short-lived import link that the app resolves through Universal Links. The plugin setup is documented in `plugin/README.md`.

`SharedKit/Sources/SharedKit/Networking/StreamableMCPClient.swift` is a separate client for user-configured MCP servers. It uses JSON-RPC over HTTP POST and enforces the read-only policy. This in-app source feature is currently disabled by `FeatureFlags.remoteDataSourcesAndMCP`; it is not required for the public plugin import flow.

---

## 7. WidgetKit Extension and Interactive App Intents

### 7.1 Widget Configuration and Timeline

`ConfigurableAIWidget` exposes Small, Medium, Large, and Lock Screen accessory families. `WidgetConfigEntity` and `WidgetConfigQuery` read the App Group widget index; the extension never opens the app's SwiftData container.

`AIWidgetTimelineProvider` loads the selected widget spec and snapshot from `AppGroupStore`, checks timeline guardrails, optionally refreshes bound local data through `WidgetDataRefresher`, and returns the cached or updated snapshot. It does not call hosted or BYOK AI services. AI-summary widgets display cached data and schedule a later check.

### 7.2 Current Timeline Guardrails

`TimelineGuardrail.decide` applies the inactivity pause, manual cadence, HealthKit lock, daily call cap, and hosted balance checks. The provider currently behaves as follows:

- Missing widget configuration or spec returns a placeholder and `.never`.
- A widget paused after seven days of app inactivity returns cached data and `.never` until the app is opened.
- Manual/tap cadence returns cached data and `.never`.
- A reached daily cap or insufficient hosted refresh balance returns cached data and checks again after 30 minutes.
- Local data refresh runs through `WidgetDataRefresher`; a locked HealthKit read retains cached data and checks again after 30 minutes.
- AI-summary mode uses the cached snapshot. AI generation itself is handled by the main app, not the extension.
- Hourly cadence schedules one hour later; `whenUnlocked` checks after 30 minutes; `autoIOS` uses deterministic timing between 30 and 60 minutes.

`HealthKit` and remote data source bindings remain behind disabled feature flags in the current app configuration.

### 7.3 Interactive App Intents

The App Group snapshot is the shared mutation store for counter increments and undo, checklist toggles, flag/state changes, and the optional tap-again write confirmation intent. These operations update the snapshot and request timeline reloads without charging AI credits. Implementations are under `SharedKit/Sources/SharedKit/Intents/`.

Picker visibility comes from the JSON index in `AppGroupStore`, filtered by `showInWidgetPicker`. This keeps picker queries independent of SwiftData.

### 7.4 Home Screen Detection and Rendering

The app can query `WidgetCenter` configurations to detect which saved widgets are currently placed. It cannot add or remove a widget programmatically; `AddToHomeScreenSheet` provides the user guide. Supported widget families and rendering modes are declared in `ConfigurableAIWidget.swift` and the shared renderer.

---

## 8. StoreKit 2 Consumable IAP & Credits Accounting

### 8.1 Product Catalog (Consumables ONLY — Zero Subscriptions)

| Product ID | Display Title | Subtitle | Price | Credits | Badge |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `app.aiwidgetmaker.credits.300` | `Starter Pack · 60 Credits` | `Build or edit 60 AI widgets` | `$1.99` fallback | `60` | — |
| `app.aiwidgetmaker.credits.1200` | `Creator Pack · 240 Credits` | `Best value — 240 AI builds & edits` | `$4.99` fallback | `240` | `Best Value` |
| `app.aiwidgetmaker.credits.4000` | `Power Pack · 800 Credits` | `800 AI builds & edits` | `$9.99` fallback | `800` | — |

The StoreKit product identifiers retain their original numeric suffixes; the in-app pack credit quantities are 60, 240, and 800. StoreKit localized prices override the fallback labels when products load.

### 8.2 Credit Consumption Schedule

| Action | Credits Mode Cost | BYOK Mode Cost |
| :--- | :--- | :--- |
| Starter grant after Apple sign-in | **`+5 credits`** | Direct to provider |
| Build or AI-edit a widget in Studio | **`-1 credit`** | `$0` app fee |
| AI background refresh summary | **`-1 credit`** | `$0` app fee |
| Ask AI quick question on a widget | **`-1 credit`** | `$0` app fee |
| Local widget taps (`+1`, score, checklist, undo) | **`0 credits`** | **`0 credits`** |
| Template Gallery (`Use Template`) | **`0 credits`** | **`0 credits`** |
| Local widget actions and local builds | **`0 credits`** | **`0 credits`** |

The `CreditCost` implementation is authoritative: the current starter grant is 5, builder cost is 1, refresh/ask cost is 1, and BYOK cost is 0. Local builds are free and do not increment the daily AI call counter because they make no AI request. HealthKit, Open-Meteo, and user-configured remote sources are feature-flagged off in the current app configuration.

### 8.3 StoreKit 2 Purchase Flow (`StoreKitCreditsManager.swift`)

The app listens to `Transaction.updates`, loads the configured consumable products, and verifies successful StoreKit transactions. When the hosted proxy is configured, the transaction JWS is posted to `/v1/credits/verify-iap` and the server balance is synchronized. A backend verification failure does not grant local credits or finish the transaction; the transaction remains available for StoreKit retry. Without a configured proxy, a verified transaction applies the pack locally. Unavailable products or unverified transactions do not grant credits. Transaction IDs are tracked and concurrent delivery from the purchase result and update listener is coalesced.

---

## 9. Current UI Structure

The SwiftUI views are authoritative for current layout and copy. The previous detailed sidebar-based screen specification has been retired because it does not match the app.

### 9.1 Root Navigation

`AIWidgetMakerApp` installs `AppCoordinator` and presents `RootView`. `RootView` shows `OnboardingFlowView` until onboarding completes, then presents `MainShellView`.

`MainShellView` keeps four `NavigationStack`s mounted and switches between these root tabs:

- **Studio** — `UnifiedStudioView`, with the widget composer, model/source menus, build progress, and current widget preview.
- **My Widgets** — `MyWidgetsBoardView`, with saved widgets and actions to open or manage them.
- **Templates** — `TemplateGalleryView`, populated by `TemplateCatalogService` and cached seed templates.
- **Settings** — `SettingsRootView`, which links to AI provider settings and usage history.

The borderless bottom bar is hidden while the keyboard is visible and while the selected stack is showing a pushed detail route. Route destinations currently include widget settings, data sources, AI provider settings, individual BYOK provider details, and the usage ledger.

### 9.2 Onboarding and Sheets

`OnboardingFlowView` is a three-step interactive intro with sample widgets and a vibe prompt. The current onboarding flow does not grant credits; hosted starter credits are granted by the backend during Apple sign-in.

`SheetHostView` presents these sheet types, selected by `AppCoordinator.activeSheet`:

- Buy credits (`BuyCreditsPaywallSheet`)
- Add to Home Screen guide (`AddToHomeScreenSheet`)
- AI data consent (`AIConsentSheet`)
- Widget source access (`AllowWidgetAccessSheet`)
- Add a data source (`AddDataSourceSheet`)
- Widget settings (`WidgetSettingsSheet`)
- Widget customization (`WidgetCustomizerSheet`)
- Apple sign-in (`AppleSignInSheet`)

There is no current `AskAISheet`, left sidebar drawer, dedicated home-screen preview screen, or widget-state simulator screen.

### 9.3 Settings and Feature-Gated Screens

Settings currently covers appearance, AI mode/account state, provider setup, help/legal links, account deletion, and app-data reset. The source and custom-provider screens have additional controls in code, but `FeatureFlags` currently disables HealthKit, location/weather, in-app REST/RSS/MCP sources, custom local LLMs, and JSON import/export. Keep docs and UI claims for these features conditional on the flag state.

Theme resolution follows the system appearance unless the user selects Light or Dark. Widget theme tokens and supported node rendering are implemented in `SharedKit/Sources/SharedKit/Rendering/`.

---

## 10. Current Guardrails and Project Capabilities

### Error Handling and Cached State

| Condition | Current behavior |
|---|---|
| Hosted AI requires sign-in or has insufficient credits | The app opens Apple sign-in when needed; insufficient balance is reported in Studio. Users can buy a StoreKit pack or choose BYOK. |
| Invalid BYOK credentials | Provider errors are surfaced as short, user-facing messages. The provider key remains editable in Settings. |
| AI service error, rate limit, or malformed response | `FriendlyError` maps service failures to user-facing copy. AI clients validate generated widget specs and use the repair path where supported. Existing widget state remains stored locally. |
| App inactive for more than seven days | AI-summary timeline updates pause when the widget's `pauseAfter7DaysInactive` setting is enabled. Local cached widget data remains available. |
| Daily AI cap or insufficient refresh balance | The WidgetKit timeline provider skips the AI refresh and returns the cached snapshot. |
| HealthKit is inaccessible while locked | The provider has a cached-state fallback; HealthKit is disabled by the current feature flags. |
| No network | Existing widget specs and snapshots remain on-device; the local compiler and local widget interactions remain available. |

### Current Capabilities and Entitlements

`project.yml` currently configures App Groups and Keychain Sharing for the app and extension, Apple Sign In and the `aiwidgetmaker.app` associated domain for the app, plus StoreKit products in `AIWidgetMaker.storekit`. Calendar and Reminders usage descriptions are present in the app Info.plist.

HealthKit, location, and local-network usage descriptions/entitlements are commented out or absent. `FeatureFlags.swift` currently disables HealthKit, location/weather, in-app REST/RSS/MCP sources, custom local LLMs, and JSON import/export. `NSAllowsLocalNetworking` and arbitrary loads are false in the current XcodeGen settings.

The app requires explicit AI consent before the first hosted or BYOK request unless the user has chosen offline-only mode. BYOK secrets are stored in Keychain. The widget extension reads widget specs and snapshots through `AppGroupStore`; it does not access the app's SwiftData model container or make AI provider calls.

---

## 11. Current Tests

Run the current iOS unit-test target with:

```bash
xcodebuild test -project AIWidgetMaker.xcodeproj -scheme AIWidgetMaker \
  -destination 'id=<your-simulator-id>' CODE_SIGNING_ALLOWED=NO
```

The tests in `AIWidgetMakerTests/` cover:

- `WidgetSpecValidatorTests` — schema, layout limits, domains, and node parameters.
- `AppIntentStateTests` — counters, undo, checklist and flag mutations, write confirmation, picker query behavior, RSS parsing, and media cache behavior.
- `MCPImportTests` — import-link parsing, onboarding deferral, widget upserts, invalid-spec rejection, and external edit prompts.
- `StreamableMCPClientTests` — Streamable HTTP parsing and read-only write blocking.
- `CreditLedgerTests` — one-time 5-credit grant, current credit costs, insufficient-balance handling, and StoreKit pack catalog.
- `TimelineGuardrailTests` — inactivity pause, daily cap, manual cadence, insufficient balance, and HealthKit lock decision.
- `ThemeResolutionTests` — appearance and widget theme resolution.

The former build-phase checklist and its stale test assertions have been removed. Use the test source files as the exact current specification.
