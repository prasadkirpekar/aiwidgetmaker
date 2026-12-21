import Foundation

// LLD §6.1/§6.4 — Dual-mode AI routing config + BYOK provider catalog (htmlUI defaults).
public enum AIMode: String, Codable, Sendable { case credits, byok }

public enum AITaskTier: Sendable { case builder, refresh }

public enum AIProviderID: String, Codable, CaseIterable, Sendable {
    case anthropic, gemini, openai, custom
    public var displayName: String {
        switch self {
        case .anthropic: return "Anthropic"
        case .gemini: return "Google Gemini"
        case .openai: return "OpenAI"
        case .custom: return "Custom / OpenRouter / Ollama"
        }
    }
    public var keychainKey: String {
        switch self {
        case .anthropic: return "byok.key.anthropic"
        case .gemini: return "byok.key.gemini"
        case .openai: return "byok.key.openai"
        case .custom: return "byok.key.custom"
        }
    }
    public var defaultEndpoint: String {
        switch self {
        case .anthropic: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .openai: return "https://api.openai.com/v1"
        case .custom: return "https://ollama.your-tailnet.ts.net/v1"
        }
    }
}

public struct AIModelOption: Codable, Equatable, Sendable, Identifiable, Hashable {
    public var id: String
    public var displayName: String

    public init(id: String, displayName: String? = nil) {
        self.id = id
        self.displayName = (displayName?.isEmpty == false) ? displayName! : id
    }
}

public struct AIProviderConfig: Codable, Equatable, Sendable, Identifiable {
    public var id: AIProviderID { providerId }
    public var providerId: AIProviderID
    public var builderModel: String
    public var refreshModel: String
    public var endpoint: String
    public var connected: Bool
    public var lastTested: String?
    public var keyError: String?
    public var availableModels: [AIModelOption] = []
    public var modelsLoadedAt: Date? = nil

    public init(providerId: AIProviderID) {
        self.providerId = providerId
        self.builderModel = ""
        self.refreshModel = ""
        self.endpoint = providerId.defaultEndpoint
        self.connected = false
    }

    public mutating func applyFetchedModels(_ models: [AIModelOption]) {
        availableModels = models
        modelsLoadedAt = Date()
        let ids = Set(models.map(\.id))
        if !ids.contains(builderModel) {
            builderModel = Self.pickDefaultBuilder(from: models, provider: providerId)
        }
        if !ids.contains(refreshModel) {
            refreshModel = Self.pickDefaultRefresh(from: models, provider: providerId)
        }
    }

    public static func pickDefaultBuilder(from models: [AIModelOption], provider: AIProviderID = .custom) -> String {
        if provider == .gemini {
            let preferred = ["gemini-3-flash-preview", "gemini-3.8-flash", "gemini-3.1-flash-lite", "gemini-3.5-flash-lite", "gemini-4-hydrogen"]
            for id in preferred {
                if let match = models.first(where: { $0.id == id }) { return match.id }
            }
        }
        let fastMarkers = ["mini", "nano", "lite", "haiku", "flash", "hydrogen"]
        if let flagship = models.first(where: { option in
            let lower = option.id.lowercased()
            return !fastMarkers.contains(where: { lower.contains($0) })
        }) {
            return flagship.id
        }
        return models.first?.id ?? ""
    }

    public static func pickDefaultRefresh(from models: [AIModelOption], provider: AIProviderID = .custom) -> String {
        if provider == .gemini {
            let preferred = ["gemini-3.1-flash-lite", "gemini-3.5-flash-lite", "gemini-3-flash-preview", "gemini-3.8-flash", "gemini-4-hydrogen"]
            for id in preferred {
                if let match = models.first(where: { $0.id == id }) { return match.id }
            }
        }
        let priorityMarkers = ["flash-lite", "flash", "hydrogen", "haiku", "nano", "mini"]
        for marker in priorityMarkers {
            if let match = models.first(where: { $0.id.lowercased().contains(marker) }) {
                return match.id
            }
        }
        return models.last?.id ?? models.first?.id ?? ""
    }

    /// Masked key for display, e.g. "sk-ant-••••9a4f" (htmlUI parity). Never logs the secret.
    public static func masked(_ key: String) -> String {
        guard key.count > 8 else { return key.isEmpty ? "" : "••••" }
        let prefix = String(key.prefix(7))
        let suffix = String(key.suffix(4))
        return "\(prefix)••••\(suffix)"
    }
}

public enum SeedProviders {
    public static func defaults() -> [AIProviderConfig] { AIProviderID.allCases.map(AIProviderConfig.init) }
}
