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

public enum AIModelQualityTier: Int, Codable, Sendable, Comparable {
    case recommended = 0
    case balanced = 1
    case lightweight = 2

    public static func < (lhs: AIModelQualityTier, rhs: AIModelQualityTier) -> Bool {
        lhs.rawValue < rhs.rawValue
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

    public static func modelQualityTier(id: String, provider: AIProviderID) -> AIModelQualityTier {
        let lower = id.lowercased()
        let lightMarkers = ["nano", "flash-lite", "-lite", "haiku", "gpt-4o-mini", "gpt-3.5", ":1b", ":2b", ":3b", "-1b", "-3b"]
        if lightMarkers.contains(where: { lower.contains($0) }) {
            return .lightweight
        }
        switch provider {
        case .openai:
            if lower.contains("mini") || lower == "gpt-4o" || lower.hasPrefix("gpt-4o-") || lower.contains("gpt-4-turbo") {
                return .balanced
            }
            return .recommended
        case .anthropic:
            if lower.contains("sonnet-4") || lower.contains("opus-4")
                || lower.contains("sonnet-5") || lower.contains("opus-5")
                || lower.hasPrefix("claude-4") || lower.hasPrefix("claude-5") {
                return .recommended
            }
            if lower.contains("3-7-sonnet") || lower.contains("3-5-sonnet") || lower.contains("3-opus") {
                return .balanced
            }
            return .lightweight
        case .gemini:
            if lower.contains("pro") || lower.contains("carbon") || lower.contains("neon") {
                return .recommended
            }
            if lower.contains("flash") || lower.contains("hydrogen") {
                return .balanced
            }
            return .balanced
        case .custom:
            if lower.contains("mini") || lower.contains(":7b") || lower.contains(":8b") {
                return .balanced
            }
            return .recommended
        }
    }

    public static func groupedModelsByTier(
        _ models: [AIModelOption],
        provider: AIProviderID
    ) -> (recommended: [AIModelOption], balanced: [AIModelOption], lightweight: [AIModelOption]) {
        let topId = pickDefaultBuilder(from: models, provider: provider)
        var rec: [AIModelOption] = []
        var bal: [AIModelOption] = []
        var light: [AIModelOption] = []
        for m in models {
            switch modelQualityTier(id: m.id, provider: provider) {
            case .recommended: rec.append(m)
            case .balanced: bal.append(m)
            case .lightweight: light.append(m)
            }
        }
        // Promote Balanced into Recommended when a key exposes no Pro/Flagship tier (e.g. Gemini Flash-only keys).
        if rec.isEmpty && !bal.isEmpty {
            rec = bal
            bal = []
        }
        if let idx = rec.firstIndex(where: { $0.id == topId }), idx > 0 {
            let first = rec.remove(at: idx)
            rec.insert(first, at: 0)
        }
        return (rec, bal, light)
    }

    public static func pickDefaultBuilder(from models: [AIModelOption], provider: AIProviderID = .custom) -> String {
        if provider == .gemini {
            let preferred = [
                "gemini-4-carbon", "gemini-3.8-pro", "gemini-3.1-pro-preview", "gemini-3-pro-preview",
                "gemini-3.8-flash", "gemini-3-flash-preview", "gemini-4-hydrogen",
                "gemini-3.1-flash-lite", "gemini-3.5-flash-lite",
            ]
            for id in preferred {
                if let match = models.first(where: { $0.id == id }) { return match.id }
            }
            if let pro = models.first(where: { modelQualityTier(id: $0.id, provider: .gemini) == .recommended }) {
                return pro.id
            }
        }
        if provider == .openai {
            let preferred = ["gpt-5.4", "gpt-5", "gpt-4.1", "gpt-5.4-mini", "gpt-4.1-mini", "gpt-5-mini", "gpt-4o", "gpt-4o-mini"]
            for id in preferred {
                if let match = models.first(where: { $0.id == id }) { return match.id }
            }
        }
        if provider == .anthropic {
            if let topRec = models.first(where: { modelQualityTier(id: $0.id, provider: .anthropic) == .recommended }) {
                // Prefer Sonnet 4.6 when alongside older/slower Opus 4.x, while respecting newer 5.x ordering.
                if let sonnet46 = models.first(where: { $0.id.lowercased().hasPrefix("claude-sonnet-4-6") }),
                   !topRec.id.lowercased().contains("-5") {
                    return sonnet46.id
                }
                return topRec.id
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
        if provider == .openai {
            let preferred = ["gpt-5.4-nano", "gpt-4.1-nano", "gpt-4o-mini", "gpt-4.1-mini", "gpt-5.4-mini"]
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
