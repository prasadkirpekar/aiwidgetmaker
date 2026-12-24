import Foundation
import SharedKit

// Unified Widget Engine v2 backend client for Hosted & BYOK relay generation,
// server compilation, v1→v2 conversion, and /v1/ai/config synchronization.

public struct PublicAIConfigResponse: Codable, Sendable {
    public struct ProviderEntry: Codable, Sendable {
        public struct ModelEntry: Codable, Sendable {
            public var id: String
            public var label: String
            public var tier: AIModelQualityTier
            public var note: String?
        }
        public var id: AIProviderID
        public var displayName: String
        public var defaultModel: String
        public var models: [ModelEntry]
    }
    public struct FeaturesEntry: Codable, Sendable {
        public var hostedAIEnabled: Bool?
        public var hostedAISalesEnabled: Bool?
        public var showPausedBanner: Bool?
        public var byokEnabled: Bool?
        public var mcpEnabled: Bool?
        public var customSourcesEnabled: Bool?
        public var sourceInferAIEnabled: Bool?
        public var defaultEngine: String?
    }
    public struct CostsEntry: Codable, Sendable {
        public var build: Int?
        public var edit: Int?
    }
    public struct PackEntry: Codable, Sendable {
        public var id: String
        public var productId: String
        public var credits: Int
        public var title: String
        public var subtitle: String
        public var badge: String?
    }
    public struct BannerEntry: Codable, Sendable, Equatable {
        public var id: String
        public var title: String
        public var message: String
        public var tone: String?
        public var ctaLabel: String?
        public var ctaAction: String?
    }
    public struct StatusEntry: Codable, Sendable {
        public var minAppVersion: String?
        public var recommendedAppVersion: String?
    }
    public struct LinksEntry: Codable, Sendable {
        public var chatgptPluginUrl: String?
        public var claudePluginUrl: String?
        public var geminiPluginUrl: String?
        public var supportUrl: String?
    }

    public var format: Int
    public var providers: [ProviderEntry]
    public var costs: CostsEntry?
    public var starterCredits: Int?
    public var features: FeaturesEntry?
    public var packs: [PackEntry]?
    public var banner: BannerEntry?
    public var status: StatusEntry?
    public var links: LinksEntry?
}

public struct RemoteAppConfig: Sendable {
    public var hostedAIEnabled: Bool = true
    public var hostedAISalesEnabled: Bool = true
    public var showPausedBanner: Bool = false
    public var byokEnabled: Bool = true
    public var mcpEnabled: Bool = true
    public var customSourcesEnabled: Bool = true
    public var defaultEngine: String = "hosted"
    public var buildCost: Int = CreditCost.newBuild
    public var editCost: Int = CreditCost.edit
    public var starterCredits: Int = CreditCost.starterGrant
    public var packs: [StoreKitCreditsManager.Pack] = StoreKitCreditsManager.fallbackPacks
    public var banner: PublicAIConfigResponse.BannerEntry?
    public var minAppVersion: String?
    public var recommendedAppVersion: String?
    public var chatgptPluginUrl: String = MCPImportService.chatgptConnectURL
    public var claudePluginUrl: String = MCPImportService.claudeConnectURL
    public var geminiPluginUrl: String = MCPImportService.geminiConnectURL
    public var supportUrl: String = "https://aiwidgetmaker.app/support"

    public static let `default` = RemoteAppConfig()

    public init() {}

    public init(from cfg: PublicAIConfigResponse) {
        let f = cfg.features
        let hosted = f?.hostedAIEnabled ?? true
        hostedAIEnabled = hosted
        hostedAISalesEnabled = hosted && (f?.hostedAISalesEnabled ?? true)
        showPausedBanner = f?.showPausedBanner ?? false
        byokEnabled = f?.byokEnabled ?? true
        mcpEnabled = f?.mcpEnabled ?? true
        customSourcesEnabled = f?.customSourcesEnabled ?? true
        defaultEngine = f?.defaultEngine ?? (hosted ? "hosted" : "byok")
        buildCost = max(1, cfg.costs?.build ?? CreditCost.newBuild)
        editCost = max(1, cfg.costs?.edit ?? CreditCost.edit)
        starterCredits = max(0, cfg.starterCredits ?? CreditCost.starterGrant)

        if let remotePacks = cfg.packs, !remotePacks.isEmpty {
            let fallbackPrices = Dictionary(uniqueKeysWithValues: StoreKitCreditsManager.fallbackPacks.map { ($0.productID, $0.priceLabel) })
            packs = remotePacks.map { p in
                StoreKitCreditsManager.Pack(
                    id: p.id,
                    productID: p.productId,
                    credits: p.credits,
                    title: p.title,
                    subtitle: p.subtitle,
                    priceLabel: fallbackPrices[p.productId] ?? "",
                    badge: p.badge
                )
            }
        }

        banner = cfg.banner
        minAppVersion = cfg.status?.minAppVersion
        recommendedAppVersion = cfg.status?.recommendedAppVersion
        if let u = cfg.links?.chatgptPluginUrl, !u.isEmpty { chatgptPluginUrl = u }
        if let u = cfg.links?.claudePluginUrl, !u.isEmpty { claudePluginUrl = u }
        if let u = cfg.links?.geminiPluginUrl, !u.isEmpty { geminiPluginUrl = u }
        if let u = cfg.links?.supportUrl, !u.isEmpty { supportUrl = u }
    }
}

public struct GeneratedWidgetResult: Sendable {
    public var spec: WidgetSpec
    public var state: WidgetState
    public var notice: String?
    public var model: String
    public var attempt: Int
    public var creditsDeducted: Int
    public var remainingBalance: Int?
}

public struct CompiledWidgetResult: Sendable {
    public var spec: WidgetSpec
    public var state: WidgetState
    public var notice: String?
}

public struct InferredSourceResponse: Decodable, Sendable {
    public struct InferredField: Decodable, Sendable {
        public var name: String
        public var type: WidgetStateType
        public var path: String
        public var tool: String?
        public var samplePreview: String?
    }
    public var ok: Bool
    public var suggestedName: String?
    public var fields: [InferredField]
    public var writes: [SourceManifestWrite]
}

public enum WidgetGenerationEngine: Sendable {
    case hosted
    case byok(provider: AIProviderID, model: String, customEndpoint: String?)
}

public struct WidgetGenerationClient: Sendable {
    public var session: URLSession
    public var relay: ProviderRelay
    public static let maxRelaySteps = 6

    private static let cachedConfigKey = "ai.config.v2.json"

    public init(session: URLSession = .shared, relay: ProviderRelay? = nil) {
        self.session = session
        self.relay = relay ?? ProviderRelay(session: session)
    }

    private func requireBaseURL() throws -> String {
        guard let base = HostedCreditsAIClient.configuredBaseURL else {
            throw AIServiceError.proxyNotConfigured
        }
        return base
    }

    private func requireSessionToken() throws -> String {
        guard let token = HostedCreditsAIClient.sessionToken, !token.isEmpty else {
            throw AIServiceError.signInRequired
        }
        return token
    }

    // MARK: - GET /v1/ai/config?platform=ios

    public static func loadCachedConfig() -> PublicAIConfigResponse? {
        guard let data = AppGroupStore.defaults.data(forKey: cachedConfigKey) else { return nil }
        return try? JSONDecoder().decode(PublicAIConfigResponse.self, from: data)
    }

    @discardableResult
    public func fetchAIConfig() async throws -> PublicAIConfigResponse {
        let base = try requireBaseURL()
        guard let url = URL(string: base + "/v1/ai/config?platform=ios") else {
            throw AIServiceError.proxyNotConfigured
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.httpMethod = "GET"
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw AIServiceError.httpStatus(status)
        }
        let decoded = try JSONDecoder().decode(PublicAIConfigResponse.self, from: data)
        AppGroupStore.defaults.set(data, forKey: Self.cachedConfigKey)
        return decoded
    }

    // MARK: - POST /v1/generate (+ /v1/generate/continue BYOK relay loop)

    public func generate(
        mode: String,
        prompt: String,
        baseSpec: WidgetSpec? = nil,
        engine: WidgetGenerationEngine,
        capabilities: WidgetCapabilities,
        onPhase: (@Sendable (Int, String?) -> Void)? = nil
    ) async throws -> GeneratedWidgetResult {
        let base = try requireBaseURL()
        let token = try requireSessionToken()

        var payload: [String: Any] = [
            "mode": mode,
            "prompt": prompt,
            "capabilities": try toJSONObject(capabilities),
        ]
        if let baseSpec {
            payload["baseSpec"] = try toJSONObject(baseSpec)
        }

        switch engine {
        case .hosted:
            payload["engine"] = ["kind": "hosted"]
            onPhase?(0, "Designing with Widget AI…")
        case .byok(let provider, let model, _):
            payload["engine"] = [
                "kind": "byok",
                "provider": provider.rawValue,
                "model": model,
            ]
            onPhase?(0, "Preparing \(model)…")
        }

        var responseData = try await postJSON(urlString: base + "/v1/generate", token: token, body: payload, timeout: 60)

        for _ in 0..<Self.maxRelaySteps {
            let step = try decodeStepResponse(responseData)
            switch step.status {
            case "done":
                guard let spec = step.spec else {
                    throw AIServiceError.generationFailed("Server returned no widget layout.")
                }
                let state = (step.state ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)).reconciled(with: spec)
                if let bal = step.remainingBalance {
                    AppGroupStore.defaults.set(bal, forKey: "credits.balance")
                }
                return GeneratedWidgetResult(
                    spec: spec,
                    state: state,
                    notice: step.notice,
                    model: step.model ?? "",
                    attempt: step.attempt ?? 1,
                    creditsDeducted: step.creditsDeducted ?? 0,
                    remainingBalance: step.remainingBalance
                )

            case "failed":
                if step.code == "insufficient_credits" {
                    throw AIServiceError.insufficientCredits
                }
                throw AIServiceError.generationFailed(step.message ?? "Couldn't build that widget.")

            case "relay":
                guard case .byok(let expectedProvider, _, let customEndpoint) = engine,
                      let sessionId = step.sessionId,
                      let relayRequest = step.request else {
                    throw AIServiceError.relayRejected("Unexpected relay response from server.")
                }
                onPhase?(min(1, max(0, (step.attempt ?? 1) - 1)), step.phase ?? "Designing with your AI key…")
                let providerResult = try await relay.execute(
                    request: relayRequest,
                    expectedProvider: expectedProvider,
                    customEndpoint: customEndpoint
                )
                onPhase?(1, "Checking layout & bindings…")
                let continuePayload: [String: Any] = [
                    "sessionId": sessionId,
                    "providerStatus": providerResult.status,
                    "providerBody": providerResult.body,
                ]
                responseData = try await postJSON(urlString: base + "/v1/generate/continue", token: token, body: continuePayload, timeout: 45)

            default:
                throw AIServiceError.generationFailed("Unexpected response status: \(step.status)")
            }
        }
        throw AIServiceError.generationFailed("Generation exceeded maximum relay steps.")
    }

    // MARK: - POST /v1/compile

    public func compile(rawSpec: Data, prompt: String = "") async throws -> CompiledWidgetResult {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let specObj = try? JSONSerialization.jsonObject(with: rawSpec) else {
            throw AIServiceError.generationFailed("Invalid widget JSON.")
        }
        let body: [String: Any] = [
            "rawModelOutput": specObj,
            "mode": "build",
            "prompt": prompt,
        ]
        let data = try await postJSON(urlString: base + "/v1/compile", token: token, body: body, timeout: 20)
        return try decodeCompiledResult(data)
    }

    // MARK: - POST /v1/convert (0 credits, deterministic v1→v2 upgrade)

    public func convertLegacyV1(rawSpecJSON: Data, rawSnapshotJSON: Data? = nil) async throws -> CompiledWidgetResult {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let specObj = try? JSONSerialization.jsonObject(with: rawSpecJSON) else {
            throw AIServiceError.generationFailed("Invalid legacy widget data.")
        }
        var body: [String: Any] = ["spec": specObj]
        if let rawSnapshotJSON, let snapObj = try? JSONSerialization.jsonObject(with: rawSnapshotJSON) {
            body["initialSnapshot"] = snapObj
        }
        let data = try await postJSON(urlString: base + "/v1/convert", token: token, body: body, timeout: 20)
        return try decodeCompiledResult(data)
    }

    // MARK: - POST /v1/sources/infer ("Connect Any API")

    public func inferSource(
        kind: RemoteSourceKind,
        name: String,
        sample: String,
        tools: [MCPToolDescriptor],
        readOnly: Bool
    ) async throws -> InferredSourceResponse {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        let wireKind: String
        switch kind {
        case .restAPI: wireKind = "rest"
        case .rss: wireKind = "rss"
        case .remoteMCP: wireKind = "mcp"
        case .shortcut: wireKind = "rest"
        }
        let truncated = DataSourceFieldInferrer.truncateUTF8(sample, maxBytes: 8_000)
        var body: [String: Any] = [
            "kind": wireKind,
            "name": String(name.prefix(64)),
            "readOnly": readOnly,
            "useAI": true,
        ]
        if !truncated.isEmpty {
            body["sample"] = truncated
        }
        if !tools.isEmpty {
            body["tools"] = tools.prefix(40).map { t in
                [
                    "name": t.name,
                    "description": String((t.description ?? "").prefix(240)),
                    "isWrite": t.isWrite,
                ] as [String: Any]
            }
        }
        let data = try await postJSON(urlString: base + "/v1/sources/infer", token: token, body: body, timeout: 15)
        return try JSONDecoder().decode(InferredSourceResponse.self, from: data)
    }

    // MARK: - Helpers

    private struct StepResponse: Decodable {
        var status: String
        var sessionId: String?
        var phase: String?
        var attempt: Int?
        var request: ProviderRelayRequest?
        var spec: WidgetSpec?
        var state: WidgetState?
        var notice: String?
        var model: String?
        var creditsDeducted: Int?
        var remainingBalance: Int?
        var code: String?
        var message: String?
    }

    private struct CompileResponse: Decodable {
        var ok: Bool
        var spec: WidgetSpec?
        var state: WidgetState?
        var notice: String?
    }

    private func decodeStepResponse(_ data: Data) throws -> StepResponse {
        try JSONCoders.isoDecoder.decode(StepResponse.self, from: data)
    }

    private func decodeCompiledResult(_ data: Data) throws -> CompiledWidgetResult {
        let decoded = try JSONCoders.isoDecoder.decode(CompileResponse.self, from: data)
        guard decoded.ok, let spec = decoded.spec else {
            throw AIServiceError.generationFailed("Couldn't convert this widget automatically.")
        }
        let st = (decoded.state ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)).reconciled(with: spec)
        return CompiledWidgetResult(spec: spec, state: st, notice: decoded.notice)
    }

    private func toJSONObject<T: Encodable>(_ value: T) throws -> Any {
        let data = try JSONCoders.isoEncoder.encode(value)
        return try JSONSerialization.jsonObject(with: data)
    }

    private func postJSON(urlString: String, token: String, body: [String: Any], timeout: TimeInterval) async throws -> Data {
        guard let url = URL(string: urlString) else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 {
            HostedCreditsAIClient.clearSession()
            throw AIServiceError.signInRequired
        }
        if status == 402 {
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let bal = obj["balance"] as? Int {
                AppGroupStore.defaults.set(bal, forKey: "credits.balance")
            }
            throw AIServiceError.insufficientCredits
        }
        // /v1/generate returns 422 with structured {"status":"failed",...} body — let caller decode it.
        if (200..<300).contains(status) || status == 422 {
            return data
        }
        struct ErrResp: Decodable { var error: String?; var detail: String?; var message: String? }
        if let err = try? JSONDecoder().decode(ErrResp.self, from: data) {
            if err.error == "hosted_ai_disabled" {
                let msg = err.detail ?? "Hosted Widget AI is temporarily paused. Connect your own API key (BYOK) or use ChatGPT, Claude, or Gemini MCP."
                throw AIServiceError.generationFailed(msg)
            }
            let detail = [err.message, err.detail, err.error].compactMap { $0 }.first
            throw AIServiceError.httpStatus(status, detail: detail)
        }
        throw AIServiceError.httpStatus(status)
    }
}
