import Foundation
import SharedKit

#if DEBUG
extension AppCoordinator {
    /// (plus optional AIWM_APPEARANCE=light|dark). Opens the target screen directly.
    func applyScreenshotRouteIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        func argValue(_ key: String) -> String? {
            for a in args where a.hasPrefix(key + "=") { return String(a.dropFirst(key.count + 1)) }
            if let i = args.firstIndex(of: key), args.indices.contains(i + 1) { return args[i + 1] }
            return nil
        }
        if let v = argValue("AIWM_APPEARANCE") {
            appearance = AppearanceMode(rawValue: v) ?? .system
        }
        guard let screen = argValue("AIWM_SCREEN") else { return }
        if ["studio-meeting", "studio-generating", "inspector", "sheet-addhome", "sheet-settings", "widgets", "sheet-customizer", "sheet-applesignin"].contains(screen),
           widgets.isEmpty {
            widgets = SeedTemplates.canonical.map { StudioWidget(spec: $0, snapshot: SeedTemplates.canonicalSnapshot(for: $0), detectedOnHomeScreen: true) }
        }
        switch screen {
        case "onboarding1": onboarded = false; obStep = 0
        case "onboarding2": onboarded = false; obStep = 1
        case "onboarding3": onboarded = false; obStep = 2
        case "studio": onboarded = true; activeView = .studio
        case "studio-meeting":
            onboarded = true; activeView = .studio
            if let mw = widgets.first(where: { $0.id == "w-meeting" }) {
                specHistory["w-meeting"] = [mw.spec]
                openWidgetInStudio("w-meeting")
            }
        case "studio-generating":
            onboarded = true; activeView = .studio; generating = true; genStep = 1
            if widgets.contains(where: { $0.id == "w-meeting" }) { openWidgetInStudio("w-meeting"); generating = true; genStep = 1 }
        case "widgets": onboarded = true; activeView = .widgets
        case "widgets-scrolled": onboarded = true; activeView = .widgets; debugScrollToBottom = true
        case "gallery-scrolled": onboarded = true; activeView = .gallery; debugScrollToBottom = true
        case "gallery-preview": onboarded = true; activeView = .gallery; debugOpenPreviewTemplateId = "hab-hydration-bar"
        case "settings-scrolled": onboarded = true; activeView = .settings; debugScrollToBottom = true
        case "gallery": onboarded = true; activeView = .gallery
        case "gallery-mood": onboarded = true; activeView = .gallery; gallerySearch = "Mood"
        case "gallery-savings": onboarded = true; activeView = .gallery; gallerySearch = "Savings"
        case "settings": onboarded = true; activeView = .settings
        case "settings-signedin": onboarded = true; activeView = .settings; mode = .credits; isSignedInWithApple = true; credits = CreditCost.starterGrant
        case "settings-byok": onboarded = true; activeView = .settings; mode = .byok
        case "settings-aiprovider": onboarded = true; activeView = .settings; path = [.aiProvider]
        case "byok": onboarded = true; activeView = .settings; path = [.byokProvider(providerId: "anthropic")]
        case "byok-openai": onboarded = true; activeView = .settings; path = [.aiProvider, .byokProvider(providerId: "openai")]
        case "datasources": onboarded = true; path = [.dataSources]
        case "ledger": onboarded = true; activeView = .settings; path = [.ledger]
        case "inspector": onboarded = true; path = [.inspector(widgetId: "w-meeting")]
        case "sheet-paywall": onboarded = true; activeSheet = .paywall
        case "sheet-addhome": onboarded = true; activeSheet = .addToHome(widgetId: "w-meeting")
        case "sheet-consent": onboarded = true; activeSheet = .consent
        case "sheet-settings": onboarded = true; activeSheet = .widgetSettings(widgetId: "w-meeting")
        case "sheet-customizer":
            onboarded = true
            let cid = widgets.first(where: { $0.id == "w-launch" })?.id ?? widgets.first?.id ?? "w-launch"
            activeSheet = .widgetCustomizer(widgetId: cid)
        case "studio-large-qa", "customizer-large-qa":
            onboarded = true
            let qaSpec = WidgetSpec(
                id: "w-large-qa",
                title: "Tozai Line Delay",
                kind: .custom,
                surfaceTheme: .obsidian,
                refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
                accentColor: .cyan,
                borderStyle: .thin,
                backgroundPattern: .grid,
                preferredFamily: .large,
                rootNode: .vStack(spacing: 8, alignment: "leading", surfaceColor: nil, children: [
                    .hStack(spacing: 6, surfaceColor: nil, children: [
                        .icon(sfSymbol: "tram.fill", size: 13, color: .cyan, chip: true),
                        .text(content: "TOZAI LINE", style: .kicker, maxLines: 1, bindKey: nil, color: .cyan),
                        .spacer,
                        .badge(label: "Delayed", color: .cyan, bindKey: nil),
                    ]),
                    .hStack(spacing: 8, surfaceColor: nil, children: [
                        .vStack(spacing: 2, alignment: "leading", surfaceColor: nil, children: [
                            .text(content: "+{delay}m", style: .metric, maxLines: 1, bindKey: nil, color: .ink),
                            .text(content: "Otemachi – Nakano", style: .caption, maxLines: 1, bindKey: nil, color: .muted),
                        ]),
                        .spacer,
                        .stepper(counterKey: "delay", label: "Delay", step: 5, minValue: 0, maxValue: 60, unitLabel: "m", color: .cyan),
                    ]),
                    .text(content: "Manual log · Heavy congestion at Nihombashi", style: .caption, maxLines: 1, bindKey: nil, color: .muted),
                    .hStack(spacing: 8, surfaceColor: nil, children: [
                        .actionButton(label: "Status", style: .subtle, color: .cyan, action: .toggleFlag(flagKey: "status")),
                        .actionButton(label: "Live Map", style: .primary, color: .cyan, action: .toggleFlag(flagKey: "map")),
                        .spacer,
                        .relativeDate(timestampBindKey: "updatedAt", style: .relative, fallbackText: "Just now", color: .muted),
                    ]),
                    .divider,
                    .text(content: "HOURLY DELAYS (MIN)", style: .kicker, maxLines: 1, bindKey: nil, color: .muted),
                    .barChart(valuesBindKey: "hourly", labelsBindKey: "labels", maxBars: 6, color: .cyan, highlightColor: .cyan, barColors: nil),
                    .text(content: "KEY TRANSFERS", style: .kicker, maxLines: 1, bindKey: nil, color: .muted),
                    .bulletList(bindKey: "bullets", fallbackItems: ["Otemachi → Chiyoda / Mita", "Takadanobaba → JR Yamanote", "Nishi-Funabashi → JR Sobu"]),
                ])
            )
            let qaSnap = WidgetSnapshot(
                widgetId: "w-large-qa",
                numbers: ["delay": 10],
                stringArrays: [
                    "labels": ["06", "07", "08", "09", "10", "11"],
                    "bullets": ["Otemachi → Chiyoda / Mita", "Takadanobaba → JR Yamanote", "Nishi-Funabashi → JR Sobu"],
                ],
                numberArrays: ["hourly": [2, 2, 5, 14, 9, 10]],
                timestamps: ["updatedAt": Date().addingTimeInterval(-300)]
            )
            widgets.removeAll { $0.id == "w-large-qa" }
            widgets.insert(StudioWidget(spec: qaSpec, snapshot: qaSnap, detectedOnHomeScreen: false), at: 0)
            activeView = .studio
            openWidgetInStudio("w-large-qa")
            if screen == "customizer-large-qa" {
                activeSheet = .widgetCustomizer(widgetId: "w-large-qa")
            }
        case "sheet-applesignin": onboarded = true; activeSheet = .appleSignIn(resumePaywall: false)
        case "datasources-calprompt":
            onboarded = true; path = [.dataSources]
            Task { await self.setNativeSourceEnabled(id: "ns-cal", enabled: true) }
        default: break
        }
    }
}
#endif
