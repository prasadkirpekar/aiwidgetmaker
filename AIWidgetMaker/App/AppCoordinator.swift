import Foundation
import SwiftUI
import UIKit
import SwiftData
import Observation
import SharedKit

// MARK: - Coordinator

@Observable
public final class AppCoordinator {
    // Persisted preferences (App Group UserDefaults, LLD §5.4)
    public var appearance: AppearanceMode = .system { didSet { Self.defaults.set(appearance.rawValue, forKey: "appearanceMode") } }
    public var mode: AIMode = .credits { didSet { Self.defaults.set(mode.rawValue, forKey: "aiMode") } }
    public var aiConsentAccepted: Bool = false { didSet { Self.defaults.set(aiConsentAccepted, forKey: "aiConsentAccepted") } }
    /// User chose "Stay Offline (Templates Only)": AI consent sheet stays dismissed
    /// and builds use the on-device compiler instead of hosted/BYOK routes.
    public var aiOfflineOnly: Bool = false { didSet { Self.defaults.set(aiOfflineOnly, forKey: "aiConsentOfflineOnly") } }
    public var onboarded: Bool = false { didSet { Self.defaults.set(onboarded, forKey: "hasCompletedOnboarding") } }
    public var dailyCallCap: Int = 20 { didSet { Self.defaults.set(dailyCallCap, forKey: "dailyAICallCap") } }

    public var activeView: AppTab = .studio
    public var studioPath: [Route] = []
    public var widgetsPath: [Route] = []
    public var galleryPath: [Route] = []
    public var settingsPath: [Route] = []

    public var path: [Route] {
        get {
            switch activeView {
            case .studio: return studioPath
            case .widgets: return widgetsPath
            case .gallery: return galleryPath
            case .settings: return settingsPath
            }
        }
        set {
            switch activeView {
            case .studio: studioPath = newValue
            case .widgets: widgetsPath = newValue
            case .gallery: galleryPath = newValue
            case .settings: settingsPath = newValue
            }
        }
    }
    public var activeSheet: SheetKind?

    public var isSignedInWithApple: Bool = false
    public var credits: Int = 0 { didSet { Self.defaults.set(credits, forKey: "credits.balance"); KeychainStore.save(key: "credits.balance", value: String(credits)) } }
    public var dailyCallsUsed: Int = 0

    public var widgets: [StudioWidget] = []
    public var studioMessages: [ChatMsg] = []
    public var widgetChats: [String: [ChatMsg]] = [:]
    public var draftWidgetId: String?
    public var studioPrompt = ""
    public var generating = false
    public var genStep = 0
    public var generatingDetail = ""
    public var pendingEscalation = false
    public var studioSize: WidgetFamilySize = .medium
    public var studioSurface: WidgetSurfaceMode = .light
    public var studioExcludedSourceIds: Set<String> = []

    public var widgetsFilter = "all"
    public var galleryFilter = "all"
    public var gallerySearch = ""
    public var ledgerFilter = "all"

    public var selectedBYOKProviderId: AIProviderID? {
        didSet {
            if let id = selectedBYOKProviderId {
                Self.defaults.set(id.rawValue, forKey: "selectedBYOKProviderId")
            } else {
                Self.defaults.removeObject(forKey: "selectedBYOKProviderId")
            }
        }
    }

    public var providers: [AIProviderConfig] = SeedProviders.defaults()
    public var nativeSources: [NativeSource] = []
    public var remoteEndpoints: [RemoteEndpoint] = []
    public var ledger: [LedgerEntry] = []
    public var toast: String?
    public var galleryTemplates: [SeedTemplates.GalleryTemplate] = []
    public var isRefreshingTemplates: Bool = false
    public var templatesLoadError: String? = nil
    public var debugScrollToBottom = false // QA harness: auto-scroll to bottom on appear
    public var debugOpenPreviewTemplateId: String? = nil // QA harness: open Gallery preview sheet on appear

    public var addToHomeSize: WidgetFamilySize = .medium
    public var addToHomeSurface: WidgetSurfaceMode = .light

    public var obStep = 0
    public var obHeroIdx = 0
    public var obDemoCups = 6
    public var obDemoTaskDone = false
    public var obTriedInteractive = false
    public var obVibe = "meetings"

    public var specHistory: [String: [WidgetSpec]] = [:]
    public var addSourceForm = AddSourceFormData()
    public var selectedPackId = "pack-1200"
    public var detectedKinds: Set<String> = []
    public var detectedHomeWidgetIds: Set<String> = []

    public let storeKit = StoreKitCreditsManager()
    let store = AppGroupStore.shared
    var modelContext: ModelContext?
    public var pendingImportId: String? {
        didSet {
            if let id = pendingImportId {
                Self.defaults.set(id, forKey: "mcp.pendingImportId")
            } else {
                Self.defaults.removeObject(forKey: "mcp.pendingImportId")
            }
        }
    }
    var pendingStudioPrompt: String?
    var starterGrantedPendingLedger = false

    public static var defaults: UserDefaults { AppGroupStore.defaults }

    public init() {
        let d = Self.defaults
        if let raw = d.string(forKey: "appearanceMode"), let a = AppearanceMode(rawValue: raw) { appearance = a }
        if let raw = d.string(forKey: "aiMode"), let m = AIMode(rawValue: raw) { mode = m }
        selectedBYOKProviderId = d.string(forKey: "selectedBYOKProviderId").flatMap(AIProviderID.init(rawValue:))
        aiConsentAccepted = d.bool(forKey: "aiConsentAccepted")
        aiOfflineOnly = d.bool(forKey: "aiConsentOfflineOnly")
        onboarded = d.bool(forKey: "hasCompletedOnboarding")
        pendingImportId = d.string(forKey: "mcp.pendingImportId")
        dailyCallCap = DailyCallTracker.cap()
        dailyCallsUsed = DailyCallTracker.used()
        if let cached = TemplateCatalogService.loadCached(), !cached.isEmpty {
            galleryTemplates = cached
        }
        isSignedInWithApple = HostedCreditsAIClient.isSignedIn
        if isSignedInWithApple {
            credits = d.integer(forKey: "credits.balance")
        } else {
            credits = 0
        }
        starterGrantedPendingLedger = false
        var builtSources: [NativeSource] = [
            NativeSource(id: "ns-cal", name: "Apple Calendar & Reminders", tech: "Read-only", enabled: true),
        ]
        if FeatureFlags.healthKit {
            builtSources.append(NativeSource(id: "ns-health", name: "Apple Health", tech: "Steps · while unlocked", enabled: false))
        }
        if FeatureFlags.locationWeather {
            builtSources.append(NativeSource(id: "ns-loc", name: "Location Services", tech: "Weather only · ~1 km", enabled: false))
            builtSources.append(NativeSource(id: "ns-weather", name: "Weather Forecast", tech: "Free · Hourly forecast", enabled: true))
        }
        nativeSources = builtSources
        remoteEndpoints = [] // No mock servers: users add their own REST/RSS/MCP endpoints.
        loadPersistedProviders()
        refreshProviderConnectivity()
        refreshNativePermissionStates()
        if ProcessInfo.processInfo.arguments.contains("AIWM_SKIP_ONBOARDING") { onboarded = true }
        #if DEBUG
        applyScreenshotRouteIfNeeded()
        #endif
    }


    public func toastMessage(_ text: String) { toast = text }

    // MARK: Deep links & Universal Links (https://aiwidgetmaker.app/open/<id>, aiwidgetmaker://open|ask|link|import)

    public static func parseImportID(from url: URL) -> String? {
        let scheme = url.scheme?.lowercased()
        let host = url.host?.lowercased()

        // Universal Link: https://aiwidgetmaker.app/open/<id> (or www.)
        if scheme == "https" && (host == "aiwidgetmaker.app" || host == "www.aiwidgetmaker.app") {
            let parts = url.pathComponents.filter { $0 != "/" }
            if parts.count == 2 && parts[0] == "open" && MCPImportService.isValidID(parts[1]) {
                return parts[1]
            }
        }

        // Custom scheme fallback: aiwidgetmaker://import?id=<id>
        if scheme == "aiwidgetmaker" && host == "import" {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            if let id = comps?.queryItems?.first(where: { $0.name == "id" })?.value?.trimmingCharacters(in: .whitespacesAndNewlines),
               MCPImportService.isValidID(id) {
                return id
            }
        }
        return nil
    }

    public static func parseImportID(fromUserInput raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), let id = parseImportID(from: url) {
            return id
        }
        return MCPImportService.isValidID(trimmed) ? trimmed : nil
    }

    public func handleDeepLink(_ url: URL) {
        if let importId = Self.parseImportID(from: url) {
            if !onboarded {
                pendingImportId = importId
                toast = "Finish setup to open your imported widget"
                return
            }
            Task { @MainActor in
                await self.importSharedWidget(id: importId)
            }
            return
        }

        guard url.scheme == "aiwidgetmaker" else { return }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let widgetId = comps?.queryItems?.first(where: { $0.name == "widgetId" })?.value
        switch url.host {
        case "open":
            if let widgetId { openWidgetInStudio(widgetId) }
        case "ask":
            if let widgetId { openWidgetInStudio(widgetId) }
        case "link":
            if let raw = comps?.queryItems?.first(where: { $0.name == "url" })?.value,
               let dest = URL(string: raw.removingPercentEncoding ?? raw) {
                UIApplication.shared.open(dest)
            }
        default: break
        }
    }
}
