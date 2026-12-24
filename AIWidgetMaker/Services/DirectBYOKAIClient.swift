import Foundation
import os
import SharedKit

// LLD §6.4 — Direct BYOK client: reads the key from Keychain, calls the vendor
// endpoint with zero intermediary. Includes 2-stage diagnostic repair + quality polish.
public struct DirectBYOKAIClient: AIServiceProtocol {
    private static let log = Logger(subsystem: "app.aiwidgetmaker", category: "ai-builder")
    public var provider: AIProviderConfig
    public var session: URLSession
    public init(provider: AIProviderConfig, session: URLSession = .shared) {
        self.provider = provider; self.session = session
    }

    private var apiKey: String? { KeychainStore.read(key: provider.providerId.keychainKey) }

    public func buildOrEditWidget(prompt: String, currentSpec: WidgetSpec?, availableSources: [String]) async throws -> WidgetBuildResult {
        try await buildOrEditWidget(prompt: prompt, currentSpec: currentSpec, availableSources: availableSources, onPhase: nil)
    }

    public func buildOrEditWidget(
        prompt: String,
        currentSpec: WidgetSpec?,
        availableSources: [String],
        onPhase: (@Sendable (Int, String?) -> Void)?
    ) async throws -> WidgetBuildResult {
        let modelLabel = provider.builderModel.isEmpty ? provider.providerId.displayName : provider.builderModel
        onPhase?(0, "Waiting for \(modelLabel)…")
        let isEdit = currentSpec != nil
        let sourcesLine = availableSources.isEmpty ? "" : "\nSources: \(availableSources.joined(separator: ", "))"
        let specLine = currentSpec.map { "\nCurrent spec: " + AISystemPrompt.compactSpecJSON($0) } ?? ""
        let nowUTC = ISO8601DateFormatter().string(from: Date())
        let userPrompt = "Request: \(prompt)\(sourcesLine)\(specLine)\nCurrent UTC: \(nowUTC)"
        let started = Date()
        let raw = try await execute(userPrompt: userPrompt, system: AISystemPrompt.contract(isEdit: isEdit), tier: .builder, jsonMode: true)
        onPhase?(1, "Putting your widget together…")
        var built: WidgetBuildResult
        var repairAttempted = false
        do {
            built = try WidgetJSONParser.parseBuildResult(raw, baseSpec: currentSpec, prompt: prompt)
        } catch {
            // Emergency JSON syntax/schema fallback (<2% of calls on flagship models) — zero polish loop on valid specs.
            repairAttempted = true
            onPhase?(1, "Fixing widget structure…")
            let diag = (error as? AIServiceError)?.diagnosticDescription ?? String(describing: error)
            Self.log.warning("build parse failed provider=\(provider.providerId.rawValue, privacy: .public) model=\(modelLabel, privacy: .public) diag=\(String(diag.prefix(220)), privacy: .public)")
            let repaired = try await execute(
                userPrompt: "Original request: \(prompt)\nError: \(diag)\n\nFix and output ONLY valid JSON:\n\(raw)",
                system: AISystemPrompt.repairContract,
                tier: .builder,
                jsonMode: true
            )
            onPhase?(1, "Finishing your preview…")
            built = try WidgetJSONParser.parseBuildResult(repaired, baseSpec: currentSpec, prompt: prompt)
        }

        let elapsedMs = Int(Date().timeIntervalSince(started) * 1000)
        Self.log.info("build ok provider=\(provider.providerId.rawValue, privacy: .public) model=\(modelLabel, privacy: .public) isEdit=\(isEdit) ms=\(elapsedMs) repair=\(repairAttempted)")
        return built
    }

    public func summarizeRefresh(spec: WidgetSpec, rawSourcePayload: String) async throws -> WidgetSnapshot {
        let prompt = "Update WidgetSnapshot fields for '\(spec.title)' from this source data (max 4000 chars). Reply with ONLY a JSON object {\"strings\":{},\"numbers\":{},\"stringArrays\":{},\"numberArrays\":{},\"timestamps\":{},\"checklists\":{}}:\n\(String(rawSourcePayload.prefix(4000)))"
        let raw = try await execute(userPrompt: prompt, system: "You maintain widget snapshot JSON. Output ONLY JSON.", tier: .refresh, jsonMode: true)
        return WidgetJSONParser.parseSnapshotPatch(raw, widgetId: spec.id)
    }

    /// Validates the provider key (or custom endpoint) and fetches live non-deprecated models.
    public func fetchModelsWithLatency() async throws -> (models: [AIModelOption], latencyMs: Int) {
        let key = (apiKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if provider.providerId != .custom && key.isEmpty {
            throw AIServiceError.byokKeyMissing(provider: provider.providerId.displayName)
        }
        let started = Date()
        let base = provider.endpoint.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let urlString: String
        switch provider.providerId {
        case .anthropic: urlString = base + "/models?limit=100"
        case .gemini: urlString = base + "/models?pageSize=100"
        case .openai, .custom: urlString = base + "/models"
        }
        guard let url = URL(string: urlString) else { throw AIServiceError.transport("Invalid endpoint") }
        var req = URLRequest(url: url, timeoutInterval: 15)
        if !key.isEmpty { applyAuth(to: &req, key: key) }
        let (data, response): (Data, URLResponse)
        do { (data, response) = try await session.data(for: req) }
        catch { throw AIServiceError.transport(FriendlyError.message(for: error)) }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 || status == 403 { throw AIServiceError.invalidKey(provider: provider.providerId.displayName, status: status) }
        guard (200..<300).contains(status) else {
            throw AIServiceError.httpStatus(status, detail: Self.extractErrorMessage(data: data))
        }
        let models = Self.parseModels(data: data, provider: provider.providerId)
        let ms = Int(Date().timeIntervalSince(started) * 1000)
        return (models, ms)
    }

    public func testKey() async throws -> String {
        let result = try await fetchModelsWithLatency()
        return "Connected · \(result.models.count) models · \(result.latencyMs)ms"
    }

    public static func parseModels(data: Data, provider: AIProviderID) -> [AIModelOption] {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        switch provider {
        case .anthropic:
            guard let items = obj["data"] as? [[String: Any]] else { return [] }
            return deduplicatedModels(items.compactMap { item in
                guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                if let retiredAt = item["retired_at"] as? String, !retiredAt.isEmpty { return nil }
                let lifecycle = ((item["lifecycle_status"] as? String) ?? (item["status"] as? String) ?? "").lowercased()
                if lifecycle == "deprecated" || lifecycle == "retired" { return nil }
                return AIModelOption(id: id, displayName: item["display_name"] as? String)
            })
        case .gemini:
            guard let items = obj["models"] as? [[String: Any]] else { return [] }
            let excludedFragments = [
                "embedding", "tts", "imagen", "image", "veo", "lyria", "aqa",
                "robotics", "computer-use", "bison", "gecko", "learnlm",
                "nano-banana", "transcribe", "customtools", "omni"
            ]
            let parsed = items.compactMap { item -> AIModelOption? in
                guard let rawName = item["name"] as? String, !rawName.isEmpty else { return nil }
                let methods = item["supportedGenerationMethods"] as? [String] ?? []
                guard methods.contains("generateContent") else { return nil }
                let id = rawName.hasPrefix("models/") ? String(rawName.dropFirst("models/".count)) : rawName
                let lowerId = id.lowercased()
                guard lowerId.hasPrefix("gemini-"), !lowerId.hasPrefix("gemini-2.") else { return nil }
                if excludedFragments.contains(where: { lowerId.contains($0) }) { return nil }
                let desc = (item["description"] as? String ?? "").lowercased()
                if desc.contains("deprecated") || desc.contains("discontinued") { return nil }
                return AIModelOption(id: id, displayName: item["displayName"] as? String)
            }
            return deduplicatedModels(parsed).sorted { a, b in
                let aAlias = a.id.hasSuffix("-latest")
                let bAlias = b.id.hasSuffix("-latest")
                if aAlias != bAlias { return !aAlias }
                return a.id.localizedStandardCompare(b.id) == .orderedDescending
            }
        case .openai:
            guard let items = obj["data"] as? [[String: Any]] else { return [] }
            let nonShutdown = items.filter { item in
                if let shutdown = item["shutdown_date"] as? String, !shutdown.isEmpty { return false }
                return true
            }
            let allowedPrefixes = ["gpt-", "o1", "o3", "o4", "chatgpt-"]
            let excludedFragments = [
                "realtime", "audio", "transcribe", "tts", "whisper", "dall-e",
                "image", "sora", "embedding", "moderation", "babbage", "davinci",
                "instruct", "search-preview", "gpt-live", "-pro", "-codex", "-healthcare",
                "gpt-3.5"
            ]
            let sortedItems = nonShutdown.sorted { a, b in
                let ca = (a["created"] as? Int) ?? (a["created"] as? Double).map(Int.init) ?? 0
                let cb = (b["created"] as? Int) ?? (b["created"] as? Double).map(Int.init) ?? 0
                if ca != cb { return ca > cb }
                let ida = a["id"] as? String ?? ""
                let idb = b["id"] as? String ?? ""
                return ida.localizedStandardCompare(idb) == .orderedDescending
            }
            let chatModels = deduplicatedModels(sortedItems.compactMap { item -> AIModelOption? in
                guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                let lower = id.lowercased()
                guard allowedPrefixes.contains(where: { lower.hasPrefix($0) }) else { return nil }
                if excludedFragments.contains(where: { lower.contains($0) }) { return nil }
                return AIModelOption(id: id)
            })
            if !chatModels.isEmpty { return chatModels }
            return deduplicatedModels(sortedItems.compactMap { ($0["id"] as? String).map { AIModelOption(id: $0) } })
        case .custom:
            if let items = obj["data"] as? [[String: Any]] {
                return deduplicatedModels(items.compactMap { item in
                    guard let id = item["id"] as? String, !id.isEmpty else { return nil }
                    return AIModelOption(id: id, displayName: item["name"] as? String)
                })
            }
            if let items = obj["models"] as? [[String: Any]] {
                return deduplicatedModels(items.compactMap { item in
                    guard let id = (item["name"] as? String) ?? (item["model"] as? String), !id.isEmpty else { return nil }
                    return AIModelOption(id: id)
                })
            }
            return []
        }
    }

    private static func deduplicatedModels(_ options: [AIModelOption]) -> [AIModelOption] {
        var seen = Set<String>()
        var result: [AIModelOption] = []
        for option in options where seen.insert(option.id).inserted {
            result.append(option)
        }
        return result
    }

    public func execute(userPrompt: String, system: String, tier: AITaskTier, jsonMode: Bool = false, timeoutOverride: TimeInterval? = nil) async throws -> String {
        let key = (apiKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if provider.providerId != .custom && key.isEmpty {
            throw AIServiceError.byokKeyMissing(provider: provider.providerId.displayName)
        }

        var fetchedModels = provider.availableModels
        var primaryModel = tier == .builder ? provider.builderModel : provider.refreshModel
        if primaryModel.isEmpty {
            let result = try await fetchModelsWithLatency()
            fetchedModels = result.models
            primaryModel = tier == .builder
                ? AIProviderConfig.pickDefaultBuilder(from: fetchedModels, provider: provider.providerId)
                : AIProviderConfig.pickDefaultRefresh(from: fetchedModels, provider: provider.providerId)
        }
        guard !primaryModel.isEmpty else {
            throw AIServiceError.transport("No compatible model available for \(provider.providerId.displayName). Open Settings → Providers to fetch models.")
        }

        let candidates = fallbackCandidates(primary: primaryModel, available: fetchedModels, tier: tier)
        var lastError: Error = AIServiceError.transport("No model responded.")
        for candidate in candidates {
            let attempts = 2
            for attempt in 0..<attempts {
                do {
                    return try await sendRequest(model: candidate, key: key, userPrompt: userPrompt, system: system, tier: tier, jsonMode: jsonMode, timeoutOverride: timeoutOverride)
                } catch let err as AIServiceError {
                    lastError = err
                    switch err {
                    case .invalidKey, .byokKeyMissing:
                        throw err
                    case .httpStatus(let code, _):
                        if code == 503 && attempt == 0 {
                            try? await Task.sleep(nanoseconds: 1_000_000_000)
                            continue
                        }
                        if code == 429 || code == 404 || code == 503 {
                            break
                        }
                        throw err
                    case .transport:
                        if attempt == 0 && timeoutOverride == nil {
                            Self.log.warning("transient transport error model=\(candidate, privacy: .public), retrying once")
                            try? await Task.sleep(nanoseconds: 1_000_000_000)
                            continue
                        }
                        break
                    default:
                        throw err
                    }
                    break
                } catch {
                    lastError = error
                    break
                }
            }
        }
        throw lastError
    }

    private func fallbackCandidates(primary: String, available: [AIModelOption], tier: AITaskTier) -> [String] {
        var ordered = [primary]
        let availableIds = Set(available.map(\.id))
        if provider.providerId == .gemini {
            let geminiFallbacks = tier == .builder
                ? ["gemini-3-flash-preview", "gemini-3.1-flash-lite", "gemini-3.5-flash-lite", "gemini-3.8-flash"]
                : ["gemini-3.1-flash-lite", "gemini-3.5-flash-lite", "gemini-3-flash-preview", "gemini-3.8-flash"]
            for id in geminiFallbacks where !ordered.contains(id) && (availableIds.isEmpty || availableIds.contains(id)) {
                ordered.append(id)
            }
        }
        for option in available where !ordered.contains(option.id) {
            if provider.providerId == .gemini && !option.id.lowercased().hasPrefix("gemini-") { continue }
            ordered.append(option.id)
            if ordered.count >= 4 { break }
        }
        return Array(ordered.prefix(4))
    }

    private func sendRequest(model: String, key: String, userPrompt: String, system: String, tier: AITaskTier, jsonMode: Bool, timeoutOverride: TimeInterval? = nil) async throws -> String {
        let timeout: TimeInterval = timeoutOverride ?? (tier == .builder ? 60 : 30)
        let base = provider.endpoint.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        var req: URLRequest
        switch provider.providerId {
        case .anthropic:
            guard let url = URL(string: base + "/messages") else { throw AIServiceError.transport("Invalid Anthropic endpoint") }
            req = URLRequest(url: url, timeoutInterval: timeout); req.httpMethod = "POST"
            req.setValue(key, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: [
                "model": model, "max_tokens": 2048, "system": system,
                "messages": [["role": "user", "content": userPrompt]],
            ])
        case .gemini:
            guard let url = URL(string: base + "/models/\(model):generateContent") else { throw AIServiceError.transport("Invalid Gemini endpoint") }
            req = URLRequest(url: url, timeoutInterval: timeout); req.httpMethod = "POST"
            req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            var body: [String: Any] = [
                "systemInstruction": ["parts": [["text": system]]],
                "contents": [["parts": [["text": userPrompt]]]],
            ]
            if jsonMode {
                body["generationConfig"] = ["responseMimeType": "application/json"]
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        case .openai, .custom:
            guard let url = URL(string: base + "/chat/completions") else { throw AIServiceError.transport("Invalid endpoint") }
            req = URLRequest(url: url, timeoutInterval: timeout); req.httpMethod = "POST"
            if !key.isEmpty { req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization") }
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            var body: [String: Any] = [
                "model": model,
                "messages": [["role": "system", "content": system], ["role": "user", "content": userPrompt]],
            ]
            if jsonMode && provider.providerId == .openai {
                body["response_format"] = ["type": "json_object"]
            }
            if provider.providerId == .openai {
                let lowerModel = model.lowercased()
                let isReasoningFamily = lowerModel.hasPrefix("o1") || lowerModel.hasPrefix("o3") || lowerModel.hasPrefix("o4") || lowerModel.hasPrefix("gpt-5") || lowerModel.hasPrefix("gpt-6")
                if !isReasoningFamily {
                    body["temperature"] = 0.2
                }
            }
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response): (Data, URLResponse)
        do { (data, response) = try await session.data(for: req) }
        catch { throw AIServiceError.transport(FriendlyError.message(for: error)) }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 || status == 403 { throw AIServiceError.invalidKey(provider: provider.providerId.displayName, status: status) }
        guard (200..<300).contains(status) else {
            throw AIServiceError.httpStatus(status, detail: Self.extractErrorMessage(data: data))
        }
        return Self.extractText(data: data, provider: provider.providerId)
    }

    private static func extractErrorMessage(data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let err = obj["error"] as? [String: Any], let msg = err["message"] as? String {
            return String(msg.prefix(200))
        }
        if let msg = obj["message"] as? String {
            return String(msg.prefix(200))
        }
        return nil
    }

    private func applyAuth(to req: inout URLRequest, key: String) {
        switch provider.providerId {
        case .anthropic:
            req.setValue(key, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        case .openai, .custom:
            req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        case .gemini:
            req.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        }
    }

    static func extractText(data: Data, provider: AIProviderID) -> String {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return String(data: data, encoding: .utf8) ?? "" }
        switch provider {
        case .anthropic:
            if let content = obj["content"] as? [[String: Any]] {
                return content.compactMap { $0["text"] as? String }.joined(separator: "\n")
            }
        case .gemini:
            if let candidates = obj["candidates"] as? [[String: Any]],
               let content = candidates.first?["content"] as? [String: Any],
               let parts = content["parts"] as? [[String: Any]] {
                let answerParts = parts.filter { ($0["thought"] as? Bool) != true }
                let chosen = answerParts.isEmpty ? parts : answerParts
                return chosen.compactMap { $0["text"] as? String }.joined(separator: "\n")
            }
        case .openai, .custom:
            if let choices = obj["choices"] as? [[String: Any]],
               let msg = choices.first?["message"] as? [String: Any] {
                return (msg["content"] as? String) ?? ""
            }
        }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
