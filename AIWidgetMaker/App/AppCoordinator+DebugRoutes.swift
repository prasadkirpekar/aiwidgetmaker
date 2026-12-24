import Foundation
import SharedKit

#if DEBUG
extension AppCoordinator {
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
            widgets = SeedTemplates.canonical.map {
                StudioWidget(spec: $0, state: SeedTemplates.canonicalState(for: $0), detectedOnHomeScreen: true)
            }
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
        case "datasources": onboarded = true; activeView = .settings; path = [.dataSources]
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
        case "studio-legacy-qa":
            onboarded = true
            let raw = Data(#"{"schemaVersion":1,"id":"w-old-qa","title":"Old Water Tracker","kind":"water","surfaceTheme":"cobalt"}"#.utf8)
            if let payload = LegacyV1WidgetPayload.detect(idFallback: "w-old-qa", titleFallback: "Old Water Tracker", specData: raw) {
                widgets.removeAll { $0.id == "w-old-qa" }
                widgets.insert(StudioWidget.legacyPlaceholder(payload: payload), at: 0)
                activeView = .widgets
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
