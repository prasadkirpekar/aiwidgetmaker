import Foundation

// Dual-mode AI routing config + server-synced BYOK provider catalog.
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

    public var hardCodedOrigin: String? {
        switch self {
        case .openai: return "https://api.openai.com"
        case .anthropic: return "https://api.anthropic.com"
        case .gemini: return "https://generativelanguage.googleapis.com"
        case .custom: return nil
        }
    }

    public var allowedPathPrefixes: [String] {
        switch self {
        case .openai: return ["/v1/chat/completions", "/v1/responses"]
        case .anthropic: return ["/v1/messages"]
        case .gemini: return ["/v1beta/models/"]
        case .custom: return ["/v1/chat/completions"]
        }
    }

    public var defaultEndpoint: String {
        switch self {
        case .anthropic: return "https://api.anthropic.com/v1"
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta"
        case .openai: return "https://api.openai.com/v1"
        case .custom: return "https://openrouter.ai/api/v1"
        }
    }
}

public enum AIModelQualityTier: String, Codable, Sendable, Comparable {
    case recommended
    case balanced
    case lightweight

    private var sortOrder: Int {
        switch self {
        case .recommended: return 0
        case .balanced: return 1
        case .lightweight: return 2
        }
    }

    public static func < (lhs: AIModelQualityTier, rhs: AIModelQualityTier) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

public struct AIModelOption: Codable, Equatable, Sendable, Identifiable, Hashable {
    public var id: String
    public var displayName: String
    public var tier: AIModelQualityTier?
    public var note: String?

    public init(id: String, displayName: String? = nil, tier: AIModelQualityTier? = nil, note: String? = nil) {
        self.id = id
        self.displayName = (displayName?.isEmpty == false) ? displayName! : id
        self.tier = tier
        self.note = note
    }
}

public struct AIProviderConfig: Codable, Equatable, Sendable, Identifiable {
    public var id: AIProviderID { providerId }
    public var providerId: AIProviderID
    public var builderModel: String
    public var endpoint: String
    public var connected: Bool
    public var lastTested: String?
    public var keyError: String?
    public var availableModels: [AIModelOption] = []
    public var modelsLoadedAt: Date? = nil

    public init(providerId: AIProviderID) {
        self.providerId = providerId
        self.builderModel = Self.seedDefaultModel(for: providerId)
        self.endpoint = providerId.defaultEndpoint
        self.connected = false
        self.availableModels = Self.seedModels(for: providerId)
    }

    public mutating func applyFetchedModels(_ models: [AIModelOption]) {
        availableModels = models
        modelsLoadedAt = Date()
        let ids = Set(models.map(\.id))
        if !ids.contains(builderModel) {
            builderModel = Self.pickDefaultBuilder(from: models, provider: providerId)
        }
    }

    public static func seedDefaultModel(for provider: AIProviderID) -> String {
        switch provider {
        case .openai: return "gpt-5.4"
        case .anthropic: return "claude-sonnet-4-6"
        case .gemini: return "gemini-3.8-flash"
        case .custom: return "openai/gpt-5.4-mini"
        }
    }

    public static func seedModels(for provider: AIProviderID) -> [AIModelOption] {
        switch provider {
        case .openai:
            return [
                AIModelOption(id: "gpt-5.4", displayName: "GPT-5.4", tier: .recommended, note: "Sharpest layouts & first-try accuracy"),
                AIModelOption(id: "gpt-5.4-mini", displayName: "GPT-5.4 Mini", tier: .balanced, note: "Fast, great for edits & daily builds"),
                AIModelOption(id: "gpt-4.1-mini", displayName: "GPT-4.1 Mini", tier: .lightweight, note: "Lowest cost option"),
            ]
        case .anthropic:
            return [
                AIModelOption(id: "claude-sonnet-4-6", displayName: "Claude Sonnet 4.6", tier: .recommended, note: "Best design sense & tool accuracy"),
                AIModelOption(id: "claude-opus-4-6", displayName: "Claude Opus 4.6", tier: .balanced, note: "Deepest reasoning for complex boards"),
                AIModelOption(id: "claude-haiku-4-5", displayName: "Claude Haiku 4.5", tier: .lightweight, note: "Fastest Anthropic option"),
            ]
        case .gemini:
            return [
                AIModelOption(id: "gemini-3.8-flash", displayName: "Gemini 3.8 Flash", tier: .recommended, note: "Fast and strong widget layouts"),
                AIModelOption(id: "gemini-2.5-pro", displayName: "Gemini 2.5 Pro", tier: .balanced, note: "Thorough multi-band boards"),
                AIModelOption(id: "gemini-2.5-flash-lite", displayName: "Gemini 2.5 Flash Lite", tier: .lightweight, note: "Ultra-fast lightweight option"),
            ]
        case .custom:
            return []
        }
    }

    public static func modelQualityTier(for option: AIModelOption, provider: AIProviderID) -> AIModelQualityTier {
        if let tier = option.tier { return tier }
        let lower = option.id.lowercased()
        let lightMarkers = ["nano", "flash-lite", "-lite", "haiku", "gpt-4o-mini", "gpt-4.1-mini", "gpt-3.5"]
        if lightMarkers.contains(where: { lower.contains($0) }) { return .lightweight }
        if lower.contains("mini") || lower.contains("opus-4") { return .balanced }
        return .recommended
    }

    public static func groupedModelsByTier(
        _ models: [AIModelOption],
        provider: AIProviderID
    ) -> (recommended: [AIModelOption], balanced: [AIModelOption], lightweight: [AIModelOption]) {
        var rec: [AIModelOption] = []
        var bal: [AIModelOption] = []
        var light: [AIModelOption] = []
        for m in models {
            switch modelQualityTier(for: m, provider: provider) {
            case .recommended: rec.append(m)
            case .balanced: bal.append(m)
            case .lightweight: light.append(m)
            }
        }
        if rec.isEmpty && !bal.isEmpty {
            rec = bal
            bal = []
        }
        let topId = pickDefaultBuilder(from: models, provider: provider)
        if let idx = rec.firstIndex(where: { $0.id == topId }), idx > 0 {
            let first = rec.remove(at: idx)
            rec.insert(first, at: 0)
        }
        return (rec, bal, light)
    }

    public static func pickDefaultBuilder(from models: [AIModelOption], provider: AIProviderID = .custom) -> String {
        if let firstRec = models.first(where: { $0.tier == .recommended }) { return firstRec.id }
        let seedId = seedDefaultModel(for: provider)
        if models.contains(where: { $0.id == seedId }) { return seedId }
        return models.first?.id ?? seedId
    }

    public static func masked(_ key: String) -> String {
        guard key.count > 8 else { return key.isEmpty ? "" : "••••" }
        return "\(key.prefix(7))••••\(key.suffix(4))"
    }
}

public enum SeedProviders {
    public static func defaults() -> [AIProviderConfig] {
        AIProviderID.allCases.map(AIProviderConfig.init)
    }
}
