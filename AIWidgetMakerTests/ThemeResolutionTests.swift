import XCTest
import SwiftUI
#if ENABLE_HEALTHKIT
import HealthKit
#endif
@testable import SharedKit
@testable import AIWidgetMaker

final class ThemeResolutionTests: XCTestCase {
    func testAppearanceResolves() {
        XCTAssertEqual(AppearanceMode.system.resolvedColorScheme(current: .dark), .dark)
        XCTAssertEqual(AppearanceMode.system.resolvedColorScheme(current: .light), .light)
        XCTAssertEqual(AppearanceMode.light.resolvedColorScheme(current: .dark), .light)
        XCTAssertEqual(AppearanceMode.dark.resolvedColorScheme(current: .light), .dark)
    }

    func testLockedWidgetColorsPreserveIdentity() {
        // Cobalt / Berry keep their light-mode identity in dark previews via dark variants.
        let cobaltLight = BrandSurface.colors(theme: .cobalt, dark: false, tinted: false)
        let cobaltDark = BrandSurface.colors(theme: .cobalt, dark: true, tinted: false)
        XCTAssertEqual(cobaltLight.background, BrandSurface.cobalt)
        XCTAssertEqual(cobaltDark.background, BrandSurface.cobaltDark)
        XCTAssertEqual(cobaltLight.ink, .white)
        XCTAssertEqual(cobaltDark.ink, .white)

        let berry = BrandSurface.colors(theme: .berry, dark: false, tinted: false)
        XCTAssertEqual(berry.background, BrandSurface.berry)
        XCTAssertEqual(BrandSurface.colors(theme: .berry, dark: true, tinted: false).background, BrandSurface.berryDark)

        let limeLight = BrandSurface.colors(theme: .lime, dark: false, tinted: false)
        XCTAssertEqual(limeLight.background, BrandSurface.lime)
        XCTAssertEqual(limeLight.ink, BrandSurface.limeInk)
        let limeDark = BrandSurface.colors(theme: .lime, dark: true, tinted: false)
        XCTAssertEqual(limeDark.background, BrandSurface.limeDarkSurface)
        XCTAssertEqual(limeDark.ink, BrandSurface.lime)
    }

    func testPaletteTokensMatchLLD() {
        XCTAssertEqual(ThemePalette.light.background, Color(hex: 0xF7F8FA))
        XCTAssertEqual(ThemePalette.dark.background, Color(hex: 0x111318))
        XCTAssertEqual(ThemePalette.light.accent, Color(hex: 0x2563EB))
        XCTAssertEqual(ThemePalette.dark.accent, Color(hex: 0x3B82F6))
    }

    func testWidgetSurfaceModeResolvesDarkIndependentlyOfSystem() {
        XCTAssertFalse(WidgetSurfaceMode.light.resolvesDark(for: .dark))
        XCTAssertFalse(WidgetSurfaceMode.light.resolvesDark(for: .light))
        XCTAssertTrue(WidgetSurfaceMode.dark.resolvesDark(for: .light))
        XCTAssertTrue(WidgetSurfaceMode.dark.resolvesDark(for: .dark))
        XCTAssertTrue(WidgetSurfaceMode.default.resolvesDark(for: .dark))
        XCTAssertFalse(WidgetSurfaceMode.default.resolvesDark(for: .light))
    }

    func testMultiColorTokensAdaptContrastForLightAndDarkCanvases() {
        XCTAssertTrue(BrandSurface.isLightCanvas(theme: .adaptive, dark: false))
        XCTAssertTrue(BrandSurface.isLightCanvas(theme: .cream, dark: false))
        XCTAssertFalse(BrandSurface.isLightCanvas(theme: .obsidian, dark: false))
        XCTAssertFalse(BrandSurface.isLightCanvas(theme: .slate, dark: false))
        XCTAssertFalse(BrandSurface.isLightCanvas(theme: .adaptive, dark: true))

        // Same hue token adapts brightness for light vs dark canvases.
        let lightCoral = BrandSurface.tokenColor(.coral, on: .cream, dark: false)
        let darkCoral = BrandSurface.tokenColor(.coral, on: .obsidian, dark: false)
        XCTAssertNotEqual(lightCoral, darkCoral)

        // Custom accent resolves `.accent` token dynamically.
        let resolvedAccent = BrandSurface.tokenColor(.accent, on: .obsidian, dark: false, accent: .mint)
        let directMint = BrandSurface.tokenColor(.mint, on: .obsidian, dark: false)
        XCTAssertEqual(resolvedAccent, directMint)

        // Neutral canvases expose crisp foreground inks.
        XCTAssertEqual(BrandSurface.colors(theme: .obsidian, dark: false, tinted: false).ink, .white)
        XCTAssertEqual(BrandSurface.colors(theme: .cream, dark: false, tinted: false).ink, Color(hex: 0x1C1917))
    }
}

#if ENABLE_HEALTHKIT
final class HealthKitUnitTests: XCTestCase {
    func testHealthKitUnitMappingAndSafeExtraction() {
        XCTAssertEqual(HealthKitReader.unit(for: .stepCount), .count())
        XCTAssertEqual(HealthKitReader.unit(for: .activeEnergyBurned), .kilocalorie())

        let kcal = HKQuantity(unit: .kilocalorie(), doubleValue: 345.5)
        XCTAssertEqual(
            HealthKitReader.extractValue(from: kcal, unit: HealthKitReader.unit(for: .activeEnergyBurned)),
            345.5
        )
        // Incompatible unit extraction must safely return 0 instead of throwing NSInvalidArgumentException.
        XCTAssertEqual(HealthKitReader.extractValue(from: kcal, unit: .count()), 0)
        XCTAssertEqual(HealthKitReader.extractValue(from: nil, unit: .count()), 0)
    }
}
#endif

final class ProviderModelsParsingTests: XCTestCase {
    func testAnthropicParsesActiveAndSkipsDeprecatedOrRetired() {
        let json = """
        {
          "data": [
            {"id": "claude-sonnet-5-5", "display_name": "Claude Sonnet 5.5"},
            {"id": "claude-haiku-5-5", "display_name": "Claude Haiku 5.5"},
            {"id": "claude-opus-4-5", "display_name": "Claude Opus 4.5", "lifecycle_status": "deprecated"},
            {"id": "claude-3-5-sonnet-20241022", "display_name": "Claude 3.5 Sonnet", "retired_at": "2025-10-01T00:00:00Z"}
          ]
        }
        """.data(using: .utf8)!
        let parsed = DirectBYOKAIClient.parseModels(data: json, provider: .anthropic)
        XCTAssertEqual(parsed.map(\.id), ["claude-sonnet-5-5", "claude-haiku-5-5"])
        XCTAssertEqual(parsed.first?.displayName, "Claude Sonnet 5.5")
    }

    func testGeminiParsesGenerateContentModelsAndSkipsDeprecatedOrNonText() {
        let json = """
        {
          "models": [
            {"name": "models/gemma-4-31b-it", "displayName": "Gemma 4 31B IT", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/nano-banana-pro-preview", "displayName": "Nano Banana Pro", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-nano-banana-3", "displayName": "Nano Banana 3", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-3.5-transcribe", "displayName": "Transcribe", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/antigravity-preview-latest", "displayName": "Antigravity Agent", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/deep-research-preview-04-2026", "displayName": "Deep Research", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-3.1-pro-preview-customtools", "displayName": "Custom Tools", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-4-carbon", "displayName": "Gemini 4 Carbon", "description": "Frontier reasoning", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-3.8-flash", "displayName": "Gemini 3.8 Flash", "description": "Fast tier", "supportedGenerationMethods": ["generateContent", "countTokens"]},
            {"name": "models/gemini-3-flash-preview", "displayName": "Gemini 3 Flash Preview", "description": "Preview", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-3.1-flash-lite", "displayName": "Gemini 3.1 Flash Lite", "description": "Lite", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/gemini-2.5-flash", "displayName": "Gemini 2.5 Flash", "description": "Legacy", "supportedGenerationMethods": ["generateContent"]},
            {"name": "models/text-embedding-004", "displayName": "Embedding", "supportedGenerationMethods": ["embedContent"]},
            {"name": "models/imagen-3.0", "displayName": "Imagen 3", "supportedGenerationMethods": ["generateContent"]}
          ]
        }
        """.data(using: .utf8)!
        let parsed = DirectBYOKAIClient.parseModels(data: json, provider: .gemini)
        XCTAssertEqual(parsed.map(\.id), ["gemini-4-carbon", "gemini-3.8-flash", "gemini-3.1-flash-lite", "gemini-3-flash-preview"])
    }

    func testOpenAIParsesNonShutdownChatModelsNewestFirst() {
        let json = """
        {
          "data": [
            {"id": "gpt-6.3-astra", "created": 1796595975},
            {"id": "gpt-6.3-astra-healthcare", "created": 1796440342},
            {"id": "gpt-live-1.1", "created": 1794980943},
            {"id": "gpt-5.5-pro", "created": 1776894349},
            {"id": "gpt-5.3-codex", "created": 1775000000},
            {"id": "gpt-5.4-mini", "created": 1772000000},
            {"id": "gpt-5.4", "created": 1772000100},
            {"id": "gpt-4o", "created": 1715000000, "shutdown_date": "2027-01-14"},
            {"id": "gpt-realtime-preview", "created": 1772000200},
            {"id": "text-embedding-3-large", "created": 1700000000}
          ]
        }
        """.data(using: .utf8)!
        let parsed = DirectBYOKAIClient.parseModels(data: json, provider: .openai)
        XCTAssertEqual(parsed.map(\.id), ["gpt-6.3-astra", "gpt-5.4", "gpt-5.4-mini"])
    }

    func testCustomParsesOpenAIAndOllamaFormats() {
        let openRouter = """
        {"data": [{"id": "openrouter/auto", "name": "OpenRouter Auto"}, {"id": "qwen/qwen3-coder"}]}
        """.data(using: .utf8)!
        XCTAssertEqual(
            DirectBYOKAIClient.parseModels(data: openRouter, provider: .custom).map(\.id),
            ["openrouter/auto", "qwen/qwen3-coder"]
        )

        let ollama = """
        {"models": [{"name": "llama3.2:latest", "model": "llama3.2:latest"}, {"name": "qwen3:8b"}]}
        """.data(using: .utf8)!
        XCTAssertEqual(
            DirectBYOKAIClient.parseModels(data: ollama, provider: .custom).map(\.id),
            ["llama3.2:latest", "qwen3:8b"]
        )
    }

    func testApplyFetchedModelsPicksSmartDefaultsAndPreservesValidSelection() {
        var config = AIProviderConfig(providerId: .anthropic)
        let fetched = [
            AIModelOption(id: "claude-opus-5-5", displayName: "Claude Opus 5.5"),
            AIModelOption(id: "claude-sonnet-5-5", displayName: "Claude Sonnet 5.5"),
            AIModelOption(id: "claude-haiku-5-5", displayName: "Claude Haiku 5.5"),
        ]
        config.applyFetchedModels(fetched)
        XCTAssertEqual(config.builderModel, "claude-opus-5-5")
        XCTAssertEqual(config.refreshModel, "claude-haiku-5-5")

        config.builderModel = "claude-sonnet-5-5"
        config.applyFetchedModels(fetched)
        XCTAssertEqual(config.builderModel, "claude-sonnet-5-5")

        var gemini = AIProviderConfig(providerId: .gemini)
        gemini.applyFetchedModels([
            AIModelOption(id: "gemini-4-carbon"),
            AIModelOption(id: "gemini-3.8-flash"),
            AIModelOption(id: "gemini-3.1-flash-lite"),
            AIModelOption(id: "gemini-3-flash-preview"),
        ])
        XCTAssertEqual(gemini.builderModel, "gemini-4-carbon")
        XCTAssertEqual(gemini.refreshModel, "gemini-3.1-flash-lite")
    }

    func testGeminiExtractTextSkipsThoughtParts() {
        let data = """
        {
          "candidates": [{
            "content": {
              "parts": [
                {"thought": true, "text": "{internal reasoning braces}"},
                {"text": "{\\"spec\\":{\\"title\\":\\"Coffee\\"}}"}
              ]
            }
          }]
        }
        """.data(using: .utf8)!
        let text = DirectBYOKAIClient.extractText(data: data, provider: .gemini)
        XCTAssertEqual(text, "{\"spec\":{\"title\":\"Coffee\"}}")
    }

    func testLiveGeminiWidgetJSONParsesAndValidates() throws {
        let flashPreviewRaw = """
        {
          "spec": {
            "schemaVersion": 1,
            "id": "w-custom-coffee",
            "title": "Daily Coffee",
            "kind": "custom",
            "surfaceTheme": "obsidian",
            "accentColor": "orange",
            "typographyScale": "normal",
            "showProgress": true,
            "refreshPolicy": {"mode": "local", "cadence": "manualTap"},
            "dataSourceBindings": [{"sourceType": "local", "sourceId": null, "readOnly": false}],
            "allowedDomains": [],
            "accessorySummary": {"title": "{cups}/{goal} cups", "titleBindKey": null, "subtitle": "Caffeine Intake", "subtitleBindKey": null, "sfSymbol": "cup.and.saucer.fill"},
            "rootNode": {
              "type": "vStack", "spacing": 12, "alignment": "leading",
              "children": [
                {"type": "hStack", "spacing": 8, "children": [
                  {"type": "icon", "sfSymbol": "cup.and.saucer.fill", "size": 14, "color": "orange", "chip": true},
                  {"type": "text", "content": "COFFEE", "style": "kicker", "color": "orange"},
                  {"type": "spacer"},
                  {"type": "actionButton", "label": "+1", "style": "primary", "color": "orange", "action": {"type": "incrementCounter", "counterKey": "cups", "step": 1, "maxValue": 12, "wrapToZero": false}}
                ]},
                {"type": "progressBar", "valueBindKey": "cups", "goalBindKey": "goal", "label": null, "color": "orange"}
              ]
            }
          },
          "initialSnapshot": {"numbers": {"cups": 0, "goal": 4}}
        }
        """
        let built = try WidgetJSONParser.parseBuildResult(flashPreviewRaw)
        XCTAssertEqual(built.spec.title, "Daily Coffee")
        XCTAssertEqual(built.spec.surfaceTheme, .obsidian)
        XCTAssertEqual(built.initialSnapshot?.numbers["goal"], 4)
    }

    func testLiveOpenAIWidgetJSONParsesAndValidates() throws {
        let gpt63Raw = """
        {"spec":{"schemaVersion":1,"id":"w-custom-coffee","title":"Daily Coffee","kind":"custom","surfaceTheme":"cream","accentColor":"orange","typographyScale":"normal","showProgress":true,"refreshPolicy":{"mode":"local","cadence":"manualTap"},"dataSourceBindings":[{"sourceType":"local","sourceId":null,"readOnly":false}],"allowedDomains":[],"accessorySummary":{"title":"{cups}/{goal} cups","titleBindKey":null,"subtitle":"Daily coffee","subtitleBindKey":null,"sfSymbol":"cup.and.saucer.fill"},"rootNode":{"type":"vStack","spacing":8,"alignment":"leading","surfaceColor":null,"children":[{"type":"hStack","spacing":6,"surfaceColor":null,"children":[{"type":"icon","sfSymbol":"cup.and.saucer.fill","size":16,"color":"orange","chip":true},{"type":"text","content":"COFFEE","style":"kicker","maxLines":1,"bindKey":null,"color":"orange"},{"type":"spacer"},{"type":"badge","label":"Today","color":"amber","bindKey":null}]},{"type":"hStack","spacing":6,"surfaceColor":null,"children":[{"type":"text","content":"{cups}","style":"metric","maxLines":1,"bindKey":null,"color":"ink"},{"type":"text","content":"of {goal} cups","style":"body","maxLines":1,"bindKey":null,"color":"muted"}]},{"type":"dotMatrix","totalDots":4,"completedBindKey":"cups","totalBindKey":"goal","color":"orange"},{"type":"spacer"},{"type":"hStack","spacing":8,"surfaceColor":null,"children":[{"type":"actionButton","label":"+1 Cup","style":"primary","color":"orange","action":{"type":"incrementCounter","counterKey":"cups","step":1,"maxValue":null,"wrapToZero":false}},{"type":"spacer"},{"type":"actionButton","label":"Undo","style":"undoPill","color":"muted","action":{"type":"undoCounter","historyKey":"undoStack"}}]}]}},"initialSnapshot":{"strings":{},"numbers":{"cups":0,"goal":4},"stringArrays":{},"numberArrays":{"undoStack":[]},"timestamps":{},"checklists":{}}}
        """
        let built = try WidgetJSONParser.parseBuildResult(gpt63Raw)
        XCTAssertEqual(built.spec.title, "Daily Coffee")
        XCTAssertEqual(built.spec.surfaceTheme, .cream)
        XCTAssertEqual(built.spec.accentColor, .orange)
        XCTAssertEqual(built.initialSnapshot?.numbers["goal"], 4)
    }

    func testAIServiceErrorLocalizedDescriptionIncludesHTTPDetail() {
        let err = AIServiceError.httpStatus(429, detail: "Quota exceeded")
        XCTAssertTrue(err.localizedDescription.contains("429"))
        XCTAssertTrue(err.localizedDescription.contains("Quota exceeded"))

        let malformed = AIServiceError.malformedJSON("Object in computed value must contain '$bind' or '$expr'")
        XCTAssertFalse(malformed.message.contains("$bind"), "UI message should stay user-friendly")
        XCTAssertTrue(malformed.diagnosticDescription.contains("$bind"), "Diagnostic description must preserve real error for repair")
    }

    func testOpenAIDefaultsPickFlagshipBuilderAndCostEffectiveRefresh() {
        var openai = AIProviderConfig(providerId: .openai)
        openai.applyFetchedModels([
            AIModelOption(id: "gpt-6.3-astra"),
            AIModelOption(id: "gpt-5.4"),
            AIModelOption(id: "gpt-5.4-mini"),
            AIModelOption(id: "gpt-4o-mini"),
        ])
        XCTAssertEqual(openai.builderModel, "gpt-5.4")
        XCTAssertEqual(openai.refreshModel, "gpt-4o-mini")
    }

    func testDeclarativeWidgetViewPreservesMultiColorTokensWithAccentSet() {
        let spec = WidgetSpec(
            id: "w-colors",
            title: "Rings",
            kind: .custom,
            surfaceTheme: .obsidian,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            accentColor: .mint,
            rootNode: .spacer
        )
        let view = DeclarativeWidgetView(spec: spec, snapshot: WidgetSnapshot(widgetId: "w-colors"), surfaceMode: .dark)
        let nilResolved = view.resolveColor(nil)
        let coralResolved = view.resolveColor(.coral)
        let greenResolved = view.resolveColor(.green)
        let accentResolved = view.resolveColor(.accent)
        let mintDirect = BrandSurface.tokenColor(.mint, on: .obsidian, dark: true, accent: .mint)
        XCTAssertEqual(nilResolved, view.colors.ink, "Uncolored primary text (nil) must resolve to crisp primary ink, not accentColor")
        XCTAssertEqual(accentResolved, mintDirect)
        XCTAssertNotEqual(coralResolved, mintDirect, "Explicit .coral must not flatten to spec.accentColor (.mint)")
        XCTAssertNotEqual(greenResolved, coralResolved, "Distinct semantic colors must stay distinct")

        // Per-node contrast guard: amber/coral on amber surface must shift to high-contrast ink.
        let amberSpec = WidgetSpec(
            id: "w-amber",
            title: "Voyage",
            kind: .custom,
            surfaceTheme: .amber,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            accentColor: .coral,
            rootNode: .spacer
        )
        let amberView = DeclarativeWidgetView(spec: amberSpec, snapshot: WidgetSnapshot(widgetId: "w-amber"), surfaceMode: .light)
        XCTAssertEqual(amberView.safeToken(.amber), .ink)
        XCTAssertEqual(amberView.safeToken(.coral), .ink)
        XCTAssertEqual(amberView.resolveColor(.amber), amberView.colors.ink)
    }

    func testEditFamilyPreservationRules() throws {
        XCTAssertFalse(AppCoordinator.promptRequestsFamilyChange("Switch to dark obsidian theme with rounded font and larger text"))
        XCTAssertTrue(AppCoordinator.promptRequestsFamilyChange("Make it a medium widget"))
        XCTAssertTrue(AppCoordinator.promptRequestsFamilyChange("Resize to large 4x4"))

        let smallCounter = WidgetSpec(
            id: "w-caff",
            title: "Caffeine",
            kind: .custom,
            surfaceTheme: .obsidian,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            preferredFamily: .small,
            layout: .heroMetric,
            slots: WidgetLayoutSlots(
                header: .text(content: "CAFFEINE", style: .kicker, maxLines: 1, bindKey: nil, color: .amber),
                primary: .text(content: "{mg} mg", style: .metric, maxLines: 1, bindKey: nil, color: nil)
            ),
            rootNode: .spacer
        )
        XCTAssertFalse(AppCoordinator.specRequiresMediumOrLarger(smallCounter))

        let withSparkline = WidgetSpec(
            id: "w-caff",
            title: "Caffeine",
            kind: .custom,
            surfaceTheme: .obsidian,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            preferredFamily: .medium,
            layout: .heroMetric,
            slots: WidgetLayoutSlots(
                header: .text(content: "CAFFEINE", style: .kicker, maxLines: 1, bindKey: nil, color: .amber),
                primary: .text(content: "{mg} mg", style: .metric, maxLines: 1, bindKey: nil, color: nil),
                secondary: .sparkline(valuesBindKey: "week", color: .amber, filled: true, height: 38)
            ),
            rootNode: .spacer
        )
        XCTAssertTrue(AppCoordinator.specRequiresMediumOrLarger(withSparkline))
    }

    func testSelectActiveProviderSwitchesBYOKProviderAndModel() {
        let coordinator = AppCoordinator()
        let prevMode = coordinator.mode
        let prevSelected = coordinator.selectedBYOKProviderId
        let prevProviders = coordinator.providers
        let prevGeminiKey = KeychainStore.read(key: AIProviderID.gemini.keychainKey)
        let prevOpenAIKey = KeychainStore.read(key: AIProviderID.openai.keychainKey)
        defer {
            if let prevGeminiKey {
                coordinator.saveProviderKey(providerId: AIProviderID.gemini.rawValue, key: prevGeminiKey)
            } else {
                coordinator.removeProviderKey(providerId: AIProviderID.gemini.rawValue)
            }
            if let prevOpenAIKey {
                coordinator.saveProviderKey(providerId: AIProviderID.openai.rawValue, key: prevOpenAIKey)
            } else {
                coordinator.removeProviderKey(providerId: AIProviderID.openai.rawValue)
            }
            coordinator.providers = prevProviders
            coordinator.persistProviders()
            coordinator.mode = prevMode
            coordinator.selectedBYOKProviderId = prevSelected
        }

        coordinator.saveProviderKey(providerId: AIProviderID.gemini.rawValue, key: "test-gem-key")
        coordinator.saveProviderKey(providerId: AIProviderID.openai.rawValue, key: "test-oai-key")

        coordinator.selectActiveProvider(.openai, builderModel: "gpt-6.3-astra")
        XCTAssertEqual(coordinator.mode, .byok)
        XCTAssertEqual(coordinator.selectedBYOKProviderId, .openai)
        XCTAssertEqual(coordinator.activeProviderWithKey()?.providerId, .openai)
        XCTAssertEqual(coordinator.activeProviderWithKey()?.builderModel, "gpt-6.3-astra")

        coordinator.selectActiveProvider(.gemini, builderModel: "gemini-3-flash-preview")
        XCTAssertEqual(coordinator.selectedBYOKProviderId, .gemini)
        XCTAssertEqual(coordinator.activeProviderWithKey()?.providerId, .gemini)
        XCTAssertEqual(coordinator.activeProviderWithKey()?.builderModel, "gemini-3-flash-preview")

        // Regression test: picking a model in BYOKProviderDetailView while in .credits mode
        // must auto-activate .byok and select that provider & model on the Studio homepage!
        coordinator.mode = .credits
        coordinator.selectProviderModel(providerId: AIProviderID.openai.rawValue, isBuilder: true, modelId: "gpt-5.4-mini")
        XCTAssertEqual(coordinator.mode, .byok)
        XCTAssertEqual(coordinator.selectedBYOKProviderId, .openai)
        XCTAssertEqual(coordinator.activeProviderWithKey()?.builderModel, "gpt-5.4-mini")
    }

    func testThreeTierModelGroupingAcrossProviders() {
        let oaiGroups = AIProviderConfig.groupedModelsByTier([
            AIModelOption(id: "gpt-5.4-nano"),
            AIModelOption(id: "gpt-5.4-mini"),
            AIModelOption(id: "gpt-5.4"),
            AIModelOption(id: "gpt-4o-mini"),
        ], provider: .openai)
        XCTAssertEqual(oaiGroups.recommended.map(\.id), ["gpt-5.4"])
        XCTAssertEqual(oaiGroups.balanced.map(\.id), ["gpt-5.4-mini"])
        XCTAssertEqual(oaiGroups.lightweight.map(\.id), ["gpt-5.4-nano", "gpt-4o-mini"])

        let antGroups = AIProviderConfig.groupedModelsByTier([
            AIModelOption(id: "claude-haiku-4-5"),
            AIModelOption(id: "claude-3-7-sonnet"),
            AIModelOption(id: "claude-sonnet-4-6"),
        ], provider: .anthropic)
        XCTAssertEqual(antGroups.recommended.map(\.id), ["claude-sonnet-4-6"])
        XCTAssertEqual(antGroups.balanced.map(\.id), ["claude-3-7-sonnet"])
        XCTAssertEqual(antGroups.lightweight.map(\.id), ["claude-haiku-4-5"])

        // Flash-only Gemini key promotes Balanced Flash into Recommended while keeping flash-lite in Lightweight
        let gemFlashOnly = AIProviderConfig.groupedModelsByTier([
            AIModelOption(id: "gemini-3.1-flash-lite"),
            AIModelOption(id: "gemini-3.8-flash"),
        ], provider: .gemini)
        XCTAssertEqual(gemFlashOnly.recommended.map(\.id), ["gemini-3.8-flash"])
        XCTAssertTrue(gemFlashOnly.balanced.isEmpty)
        XCTAssertEqual(gemFlashOnly.lightweight.map(\.id), ["gemini-3.1-flash-lite"])
    }
}

final class DataSourcePipelineTests: XCTestCase {
    func testJSONSampleCompactorScrubsSecretsTrimsArraysAndExtractsPaths() {
        let payload = """
        {
          "api_key": "super-secret",
          "bitcoin": {"usd": 94210.5, "usd_24h_change": 2.4},
          "items": [
            {"title": "First"},
            {"title": "Second"},
            {"title": "Third"}
          ]
        }
        """.data(using: .utf8)!
        let compacted = JSONSampleCompactor.compactAndDescribe(data: payload)
        XCTAssertNotNil(compacted)
        XCTAssertFalse(compacted?.sample.contains("super-secret") ?? true)
        XCTAssertFalse(compacted?.sample.contains("Third") ?? true)
        XCTAssertTrue(compacted?.paths.contains(where: { $0.contains("$.bitcoin.usd") }) ?? false)
        XCTAssertTrue(compacted?.paths.contains(where: { $0.contains("$.items[*].title") }) ?? false)
    }

    func testJSONPathExtractorAppliesRESTAndMCPWrappedPayloads() {
        let restJSON = """
        {
          "bitcoin": {"usd": 94210},
          "articles": [
            {"title": "Alpha", "score": 10},
            {"title": "Beta", "score": 25}
          ]
        }
        """.data(using: .utf8)!
        var snap = WidgetSnapshot(widgetId: "w-test")
        let updated = JSONPathExtractor.apply(
            fieldMap: [
                "price": "$.bitcoin.usd",
                "headline": "$.articles[0].title",
                "titles": "$.articles[*].title",
                "scores": "$.articles[*].score"
            ],
            jsonData: restJSON,
            to: &snap
        )
        XCTAssertTrue(updated)
        XCTAssertEqual(snap.numbers["price"], 94210)
        XCTAssertEqual(snap.strings["headline"], "Alpha")
        XCTAssertEqual(snap.stringArrays["titles"], ["Alpha", "Beta"])
        XCTAssertEqual(snap.numberArrays["scores"], [10, 25])

        let mcpWrapped = """
        {"jsonrpc":"2.0","id":"2","result":{"content":[{"type":"text","text":"{\\"openPRs\\":7,\\"repo\\":\\"aiwidgetmaker\\"}"}]}}
        """.data(using: .utf8)!
        var mcpSnap = WidgetSnapshot(widgetId: "w-mcp")
        XCTAssertTrue(JSONPathExtractor.apply(fieldMap: ["prs": "$.openPRs", "repo": "$.repo"], jsonData: mcpWrapped, to: &mcpSnap))
        XCTAssertEqual(mcpSnap.numbers["prs"], 7)
        XCTAssertEqual(mcpSnap.strings["repo"], "aiwidgetmaker")
    }

    func testRSSFeedParserParsesRSSAndAtomAndAppliesFieldMap() {
        let rssXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0"><channel>
          <title>Tech Brief</title>
          <item><title>Swift 6 Update</title><link>https://example.com/1</link><pubDate>Mon, 15 Dec 2026</pubDate></item>
          <item><title>WidgetKit Tips</title><link>https://example.com/2</link><pubDate>Sun, 14 Dec 2026</pubDate></item>
        </channel></rss>
        """.data(using: .utf8)!
        let parsedRSS = RSSFeedParser.parse(data: rssXML)
        XCTAssertEqual(parsedRSS?.feedTitle, "Tech Brief")
        XCTAssertEqual(parsedRSS?.items.map(\.title), ["Swift 6 Update", "WidgetKit Tips"])

        var snap = WidgetSnapshot(widgetId: "w-rss")
        if let parsedRSS {
            RSSFeedParser.apply(parsedRSS, fieldMap: ["customTitle": "rss.latestTitle", "total": "rss.count"], to: &snap)
        }
        XCTAssertEqual(snap.strings["feedTitle"], "Tech Brief")
        XCTAssertEqual(snap.strings["customTitle"], "Swift 6 Update")
        XCTAssertEqual(snap.numbers["total"], 2)
        XCTAssertEqual(snap.stringArrays["bullets"], ["Swift 6 Update", "WidgetKit Tips"])

        let atomXML = """
        <feed xmlns="http://www.w3.org/2005/Atom">
          <title>Releases</title>
          <entry><title>v2.0.0</title><link href="https://example.com/v2"/><updated>2026-12-15T10:00:00Z</updated></entry>
        </feed>
        """.data(using: .utf8)!
        let parsedAtom = RSSFeedParser.parse(data: atomXML)
        XCTAssertEqual(parsedAtom?.feedTitle, "Releases")
        XCTAssertEqual(parsedAtom?.items.first?.link, "https://example.com/v2")
    }

    func testRESTTokenClientSendsCustomAndBearerHeaders() async throws {
        final class HeaderCaptureProtocol: URLProtocol {
            static var lastHeaders: [String: String] = [:]
            override class func canInit(with request: URLRequest) -> Bool { true }
            override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
            override func startLoading() {
                Self.lastHeaders = request.allHTTPHeaderFields ?? [:]
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
                client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
                client?.urlProtocol(self, didLoad: Data("{}".utf8))
                client?.urlProtocolDidFinishLoading(self)
            }
            override func stopLoading() {}
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [HeaderCaptureProtocol.self]
        let client = RESTTokenClient(session: URLSession(configuration: cfg))

        _ = try await client.fetchData(urlString: "https://example.com/api", authHeader: "X-API-Key", token: "secret123")
        XCTAssertEqual(HeaderCaptureProtocol.lastHeaders["X-API-Key"], "secret123")

        _ = try await client.fetchData(urlString: "https://example.com/api", authHeader: "Authorization: Bearer", token: "tok999")
        XCTAssertEqual(HeaderCaptureProtocol.lastHeaders["Authorization"], "Bearer tok999")
    }

    func testWidgetDataBindingFieldMapRoundTripsAndValidates() throws {
        var spec = SeedTemplates.canonical[0]
        spec.dataSourceBindings = [
            WidgetDataBinding(
                sourceType: .remoteMCP,
                sourceId: "src-123",
                mcpToolName: "get_status",
                mcpArgumentsJSON: "{\"team\":\"ios\"}",
                fieldMap: ["headline": "$.status", "openCount": "$.count"],
                readOnly: true
            )
        ]
        let validated = try WidgetSpecValidator.validate(spec)
        let data = try JSONEncoder().encode(validated)
        let decoded = try JSONDecoder().decode(WidgetSpec.self, from: data)
        XCTAssertEqual(decoded.dataSourceBindings.first?.mcpArgumentsJSON, "{\"team\":\"ios\"}")
        XCTAssertEqual(decoded.dataSourceBindings.first?.fieldMap?["headline"], "$.status")

        var tooMany = spec
        var largeMap: [String: String] = [:]
        for i in 0...25 { largeMap["k\(i)"] = "$.v\(i)" }
        tooMany.dataSourceBindings = [WidgetDataBinding(sourceType: .restToken, sourceId: "src-1", fieldMap: largeMap)]
        XCTAssertThrowsError(try WidgetSpecValidator.validate(tooMany))
    }

    func testAppGroupStoreSourcesRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("aiwm-sources-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = AppGroupStore(baseURL: dir)
        let cfg = SharedDataSourceConfig(
            id: "src-1",
            kind: .restAPI,
            name: "Crypto Price",
            url: "https://api.example.com/price",
            authHeader: "X-API-Key",
            readOnly: true,
            enabled: true,
            tools: [],
            sampleResponse: "{\"usd\":94000}",
            sampleSchema: ["$.usd (number: 94000)"],
            sampleCapturedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        store.saveSources([cfg])
        let loaded = store.loadSources()
        XCTAssertEqual(loaded, [cfg])
    }
}
