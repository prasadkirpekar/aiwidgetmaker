import Foundation

/// Centralized rollout toggles for v1.0 App Store submission.
/// All deferred features remain compiled/preserved and can be re-enabled in v1.1/v1.2.
public enum FeatureFlags {
    // v1.1 — Backend proxy, StoreKit consumable packs & usage ledger
    public static let hostedCreditsAndIAP = true

    // v1.2 — Additional permissions, remote sources & custom local servers
    public static let healthKit = false
    public static let locationWeather = false
    public static let serverWeather = true
    public static let remoteDataSourcesAndMCP = true
    public static let customLocalLLM = false
    public static let jsonImportExport = false

    // v1.0 — Core local/calendar experience
    public static let calendarAndReminders = true

    public static var visibleProviders: [AIProviderID] {
        customLocalLLM ? AIProviderID.allCases : AIProviderID.allCases.filter { $0 != .custom }
    }
}
