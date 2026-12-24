import Foundation

// Key-safe BYOK provider relay (Design Doc §7).
// INVARIANT: The server NEVER supplies a host or auth header.
// This client builds URLs strictly from hard-coded provider origins (or the
// device-saved custom HTTPS endpoint), allows only POST to allowlisted paths,
// strips all server headers except Content-Type, and injects the Keychain key directly.

public struct ProviderRelayRequest: Codable, Equatable, Sendable {
    public var provider: String
    public var path: String
    public var headers: [String: String]?
    public var body: [String: JSONValue]

    public init(provider: String, path: String, headers: [String: String]? = nil, body: [String: JSONValue] = [:]) {
        self.provider = provider
        self.path = path
        self.headers = headers
        self.body = body
    }
}

public enum ProviderRelayError: Error, Equatable, Sendable, LocalizedError {
    case providerMismatch(expected: String, got: String)
    case pathRejected(String)
    case invalidEndpoint(String)
    case missingAPIKey(provider: String)
    case invalidKey(provider: String, status: Int)
    case transport(String)
    case httpStatus(Int, detail: String?)

    public var errorDescription: String? {
        switch self {
        case .providerMismatch:
            return "Blocked an unexpected AI provider request."
        case .pathRejected:
            return "Blocked an unapproved AI endpoint path."
        case .invalidEndpoint:
            return "Your custom AI endpoint URL isn't valid."
        case .missingAPIKey(let p):
            return "No \(p) API key saved yet. Add one in Settings to continue."
        case .invalidKey(let p, _):
            return "Your \(p) API key wasn't accepted. Double-check the key and try again."
        case .transport(let d):
            return "Connection issue: \(d)"
        case .httpStatus(let code, let detail):
            return detail.map { "Provider error (\(code)): \($0)" } ?? "Provider error (\(code))."
        }
    }
}

public struct ProviderRelay: Sendable {
    public var session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public static func validateAndBuildURL(
        for request: ProviderRelayRequest,
        expectedProvider: AIProviderID,
        customEndpoint: String? = nil
    ) throws -> URL {
        guard request.provider.lowercased() == expectedProvider.rawValue else {
            throw ProviderRelayError.providerMismatch(expected: expectedProvider.rawValue, got: request.provider)
        }

        let path = request.path
        guard path.hasPrefix("/"),
              !path.contains(".."),
              !path.contains("//"),
              !path.contains("\r"),
              !path.contains("\n"),
              !path.contains("?"),
              !path.contains("#"),
              !path.contains("@"),
              expectedProvider.allowedPathPrefixes.contains(where: { path.hasPrefix($0) }) else {
            throw ProviderRelayError.pathRejected(path)
        }

        let baseString: String
        if let hardCoded = expectedProvider.hardCodedOrigin {
            baseString = hardCoded
        } else {
            let trimmed = (customEndpoint ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  let comps = URLComponents(string: trimmed),
                  let scheme = comps.scheme?.lowercased(),
                  (scheme == "https" || scheme == "http"),
                  let host = comps.host, !host.isEmpty,
                  comps.user == nil, comps.password == nil else {
                throw ProviderRelayError.invalidEndpoint(trimmed)
            }
            var normalized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
            // Strip trailing /v1 so e.g. https://openrouter.ai/api/v1 + /v1/chat/completions
            // resolves cleanly to https://openrouter.ai/api/v1/chat/completions.
            if path.hasPrefix("/v1/") && normalized.lowercased().hasSuffix("/v1") {
                normalized = String(normalized.dropLast(3))
            }
            baseString = normalized
        }

        guard let url = URL(string: baseString + path),
              let finalHost = url.host, !finalHost.isEmpty else {
            throw ProviderRelayError.invalidEndpoint(baseString + path)
        }
        return url
    }

    public static func buildURLRequest(
        for request: ProviderRelayRequest,
        expectedProvider: AIProviderID,
        apiKey: String?,
        customEndpoint: String? = nil,
        timeout: TimeInterval = 60
    ) throws -> URLRequest {
        let url = try validateAndBuildURL(for: request, expectedProvider: expectedProvider, customEndpoint: customEndpoint)
        let key = (apiKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if expectedProvider != .custom && key.isEmpty {
            throw ProviderRelayError.missingAPIKey(provider: expectedProvider.displayName)
        }

        var urlReq = URLRequest(url: url, timeoutInterval: timeout)
        urlReq.httpMethod = "POST"
        // Drop ALL server-supplied headers (auth, cookie, host, etc.) — set Content-Type only.
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlReq.setValue("application/json", forHTTPHeaderField: "Accept")

        if !key.isEmpty {
            switch expectedProvider {
            case .openai, .custom:
                urlReq.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            case .anthropic:
                urlReq.setValue(key, forHTTPHeaderField: "x-api-key")
                urlReq.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            case .gemini:
                urlReq.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            }
        }

        urlReq.httpBody = try JSONEncoder().encode(request.body)
        return urlReq
    }

    public func execute(
        request: ProviderRelayRequest,
        expectedProvider: AIProviderID,
        customEndpoint: String? = nil,
        apiKeyOverride: String? = nil
    ) async throws -> (status: Int, body: Any) {
        let key = apiKeyOverride ?? KeychainStore.read(key: expectedProvider.keychainKey)
        let urlReq = try Self.buildURLRequest(
            for: request,
            expectedProvider: expectedProvider,
            apiKey: key,
            customEndpoint: customEndpoint
        )
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlReq)
        } catch {
            throw ProviderRelayError.transport(error.localizedDescription)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let bodyObj = (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]))
            ?? ["raw": String(data: data.prefix(2000), encoding: .utf8) ?? ""]
        return (status, bodyObj)
    }

    /// Probes provider key validity & fetches live models against hard-coded provider origins.
    public func fetchModelsWithLatency(
        provider: AIProviderID,
        customEndpoint: String? = nil,
        fallbackModels: [AIModelOption] = []
    ) async throws -> (models: [AIModelOption], latencyMs: Int) {
        let key = (KeychainStore.read(key: provider.keychainKey) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if provider != .custom && key.isEmpty {
            throw ProviderRelayError.missingAPIKey(provider: provider.displayName)
        }

        let started = Date()
        let urlString: String
        switch provider {
        case .openai: urlString = "https://api.openai.com/v1/models"
        case .anthropic: urlString = "https://api.anthropic.com/v1/models?limit=100"
        case .gemini: urlString = "https://generativelanguage.googleapis.com/v1beta/models?pageSize=100"
        case .custom:
            let base = (customEndpoint ?? provider.defaultEndpoint)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            urlString = base + "/models"
        }

        guard let url = URL(string: urlString) else {
            throw ProviderRelayError.invalidEndpoint(urlString)
        }
        var req = URLRequest(url: url, timeoutInterval: 15)
        if !key.isEmpty {
            switch provider {
            case .openai, .custom:
                req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            case .anthropic:
                req.setValue(key, forHTTPHeaderField: "x-api-key")
                req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            case .gemini:
                req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            }
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw ProviderRelayError.transport(error.localizedDescription)
        }

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 || status == 403 {
            throw ProviderRelayError.invalidKey(provider: provider.displayName, status: status)
        }
        guard (200..<300).contains(status) else {
            let detail = Self.extractErrorMessage(data: data)
            throw ProviderRelayError.httpStatus(status, detail: detail)
        }

        let parsed = Self.parseModels(data: data, provider: provider, serverTiers: fallbackModels)
        let finalModels = parsed.isEmpty ? fallbackModels : parsed
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        return (finalModels, ms)
    }

    public static func parseModels(data: Data, provider: AIProviderID, serverTiers: [AIModelOption] = []) -> [AIModelOption] {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let tierById = Dictionary(uniqueKeysWithValues: serverTiers.compactMap { m in m.tier.map { (m.id, $0) } })
        let noteById = Dictionary(uniqueKeysWithValues: serverTiers.compactMap { m in m.note.map { (m.id, $0) } })

        func option(id: String, name: String? = nil) -> AIModelOption {
            AIModelOption(id: id, displayName: name, tier: tierById[id], note: noteById[id])
        }

        switch provider {
        case .anthropic:
            guard let items = obj["data"] as? [[String: Any]] else { return [] }
            return dedupe(items.compactMap { item in
                guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                if let retiredAt = item["retired_at"] as? String, !retiredAt.isEmpty { return nil }
                let lifecycle = ((item["lifecycle_status"] as? String) ?? (item["status"] as? String) ?? "").lowercased()
                if lifecycle == "deprecated" || lifecycle == "retired" { return nil }
                return option(id: id, name: item["display_name"] as? String)
            })
        case .gemini:
            guard let items = obj["models"] as? [[String: Any]] else { return [] }
            let excluded = ["embedding", "tts", "imagen", "image", "veo", "lyria", "aqa", "robotics", "computer-use", "bison", "gecko", "learnlm", "nano-banana", "transcribe", "customtools", "omni"]
            return dedupe(items.compactMap { item in
                guard let rawName = item["name"] as? String, !rawName.isEmpty else { return nil }
                let methods = item["supportedGenerationMethods"] as? [String] ?? []
                guard methods.contains("generateContent") else { return nil }
                let id = rawName.hasPrefix("models/") ? String(rawName.dropFirst(7)) : rawName
                let lower = id.lowercased()
                guard lower.hasPrefix("gemini-") else { return nil }
                if excluded.contains(where: { lower.contains($0) }) { return nil }
                return option(id: id, name: item["displayName"] as? String)
            })
        case .openai:
            guard let items = obj["data"] as? [[String: Any]] else { return [] }
            let allowed = ["gpt-", "o1", "o3", "o4", "chatgpt-"]
            let excluded = ["realtime", "audio", "transcribe", "tts", "whisper", "dall-e", "image", "sora", "embedding", "moderation", "babbage", "davinci", "instruct", "search-preview", "gpt-live", "-pro", "-codex", "-healthcare", "gpt-3.5"]
            let sorted = items.sorted { a, b in
                let ca = (a["created"] as? Int) ?? (a["created"] as? Double).map(Int.init) ?? 0
                let cb = (b["created"] as? Int) ?? (b["created"] as? Double).map(Int.init) ?? 0
                return ca != cb ? ca > cb : ((a["id"] as? String ?? "") > (b["id"] as? String ?? ""))
            }
            return dedupe(sorted.compactMap { item in
                if let shutdown = item["shutdown_date"] as? String, !shutdown.isEmpty { return nil }
                guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                let lower = id.lowercased()
                guard allowed.contains(where: { lower.hasPrefix($0) }),
                      !excluded.contains(where: { lower.contains($0) }) else { return nil }
                return option(id: id)
            })
        case .custom:
            if let items = obj["data"] as? [[String: Any]] {
                return dedupe(items.compactMap { item in
                    guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                    return option(id: id, name: item["name"] as? String)
                })
            }
            if let items = obj["models"] as? [[String: Any]] {
                return dedupe(items.compactMap { item in
                    guard let id = (item["name"] as? String) ?? (item["model"] as? String), !id.isEmpty else { return nil }
                    return option(id: id, name: id)
                })
            }
            return []
        }
    }

    private static func dedupe(_ models: [AIModelOption]) -> [AIModelOption] {
        var seen = Set<String>()
        return models.filter { seen.insert($0.id).inserted }
    }

    private static func extractErrorMessage(data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let err = obj["error"] as? [String: Any], let msg = err["message"] as? String { return msg }
        if let msg = obj["error"] as? String { return msg }
        if let msg = obj["message"] as? String { return msg }
        return nil
    }
}
