# AI Widget Maker

AI Widget Maker is a native iOS app for building and running configurable Home Screen widgets. The app is written in SwiftUI for iOS 17 and later, with WidgetKit, App Intents, SwiftData, and StoreKit 2.

The app's main navigation is a four tab bar: **Studio**, **My Widgets**, **Templates**, and **Settings**. Studio accepts a natural language build or edit prompt and shows a native widget preview. Users can use hosted Widget AI credits, configure a supported provider API key (BYOK), or use the deterministic local compiler by choosing offline-only mode or when the hosted proxy is unconfigured.

## Open and run

```bash
brew install xcodegen        # once
xcodegen generate            # regenerate AIWidgetMaker.xcodeproj from project.yml
open AIWidgetMaker.xcodeproj # run scheme "AIWidgetMaker" on an iOS 17+ simulator/device
```

- **Simulator:** unsigned builds are supported with `CODE_SIGNING_ALLOWED=NO`. Without the App Group entitlement, shared files use the app's documents container.
- **Device:** `project.yml` defines the team, bundle IDs (`app.aiwidgetmaker` and `app.aiwidgetmaker.widgets`), and App Group (`group.app.aiwidgetmaker.shared`).
- **StoreKit testing:** attach `AIWidgetMaker.storekit` to the scheme under Edit Scheme → Run → Options. The products are `app.aiwidgetmaker.credits.300`, `.1200`, and `.4000`. The app displays fallback pack labels if StoreKit products are unavailable. Hosted purchases are credited only after backend verification; a temporary verification failure leaves the transaction pending for retry.
- **QA launch flag:** pass `AIWM_SKIP_ONBOARDING` to skip onboarding.

## Architecture

| Area | Implementation |
|---|---|
| Widget definition and validation | Schema v1 in `SharedKit/Sources/SharedKit/Models/WidgetSpec.swift`, `WidgetNode+Codable.swift`, and `Validation/WidgetSpecValidator.swift` defines a typed widget tree, reusable named components, and bounded snapshot conditions. Unknown versions, component cycles, unsafe expressions, and oversized expanded layouts are rejected. |
| Shared widget rendering | `SharedKit/Sources/SharedKit/Rendering/` renders the same `WidgetSpec` in the app and WidgetKit extension. |
| App state and persistence | SwiftData stores app records; `SharedKit/Sources/SharedKit/Storage/AppGroupStore.swift` shares widget specs, snapshots, and picker index with the extension. Secrets are stored in Keychain. |
| App navigation and flows | `AIWidgetMaker/Views/` contains the four tab roots, onboarding, studio, widget board, gallery, settings, and sheets. `AIWidgetMaker/App/AppCoordinator*.swift` coordinates app state and actions. |
| AI generation | `AIWidgetMaker/Services/` contains hosted Widget AI, direct BYOK clients, and `LocalWidgetCompiler`. Hosted AI uses the Cloudflare Worker at `https://api.aiwidgetmaker.app` by default; `hostedProxyBaseURL` can override it for staging. |
| Widget extension | `AIWidgetMakerWidgets/` reads App Group JSON snapshots and applies timeline guardrails. It does not call AI providers; AI refreshes use cached snapshots. |
| Backend and MCP imports | `BackendProxy/src/` contains the Cloudflare Worker for hosted AI, Apple sign-in and credits, templates, short lived widget imports, Universal Links, and the Streamable HTTP MCP endpoint. `plugin/` documents the ChatGPT and Claude connector. |
| Web prototype | `htmlUI/` contains the interactive HTML prototype. It is a design reference; the SwiftUI code describes the shipped app navigation and behavior. |

## Credit model

The current app grants **5 starter credits** after sign-in. A hosted Studio build or edit costs **1 credit**; BYOK and local builds cost **0 credits**. Local builds also do not count toward the daily AI call limit because they make no AI request. The in-app fallback StoreKit catalog lists packs of 60, 240, and 800 credits for the product IDs above, with fallback prices of $1.99, $4.99, and $9.99. StoreKit's localized product price is used when available.

## Feature rollout

The app has implementations for additional data sources and remote endpoints, but runtime availability is controlled by `SharedKit/Sources/SharedKit/Models/FeatureFlags.swift`. In the current configuration, Calendar and Reminders and hosted credits are enabled. HealthKit, location/weather, user-configured REST/RSS/MCP sources, custom local LLMs, and JSON import/export are disabled. The backend's public MCP widget creation and import flow is separate from the disabled in-app remote data-source feature.

## Tests

Run the iOS test target with:

```bash
xcodebuild test -project AIWidgetMaker.xcodeproj -scheme AIWidgetMaker \
  -destination 'id=<your-simulator-id>' CODE_SIGNING_ALLOWED=NO
```

The current `AIWidgetMakerTests/` target covers widget validation, App Intent state mutations, MCP import and client behavior, credit accounting, WidgetKit timeline guardrails, and theme resolution. The LLD's old step-by-step build plan and exact test assertions have been replaced with a current test summary because the implementation and feature flags have changed since that plan was written.
