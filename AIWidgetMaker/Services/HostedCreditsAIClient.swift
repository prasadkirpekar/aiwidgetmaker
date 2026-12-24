import Foundation
import CryptoKit
import SharedKit

// Stateless Widget AI Credits Proxy client (Cloudflare Workers + D1 + Workers AI + Sign in with Apple).
// Base URL defaults to https://api.aiwidgetmaker.app and can be overridden via
// UserDefaults key "hostedProxyBaseURL" for staging/testing.
public struct HostedCreditsAIClient: AIServiceProtocol {
    public var session: URLSession
    public static let defaultBaseURL = "https://api.aiwidgetmaker.app"
    public static let sessionTokenKey = "widgetai.sessionToken"
    public static let appleUserIdKey = "widgetai.appleUserId"

    public static var configuredBaseURL: String? {
        let raw = AppGroupStore.defaults.string(forKey: "hostedProxyBaseURL") ?? defaultBaseURL
        guard !raw.isEmpty, !raw.contains("example") else { return nil }
        return raw.hasSuffix("/") ? String(raw.dropLast()) : raw
    }

    public static var sessionToken: String? {
        let t = KeychainStore.read(key: sessionTokenKey)
        return (t?.isEmpty == false) ? t : nil
    }

    public static var appleUserId: String? {
        let u = KeychainStore.read(key: appleUserIdKey)
        return (u?.isEmpty == false) ? u : nil
    }

    public static var isSignedIn: Bool {
        sessionToken != nil
    }

    public static func clearSession() {
        KeychainStore.delete(key: sessionTokenKey)
        KeychainStore.delete(key: appleUserIdKey)
        AppGroupStore.defaults.set(0, forKey: "credits.balance")
    }

    public var isConfigured: Bool { Self.configuredBaseURL != nil }

    public init(session: URLSession = .shared) { self.session = session }

    private func requireBaseURL() throws -> String {
        guard let base = Self.configuredBaseURL else { throw AIServiceError.proxyNotConfigured }
        return base
    }

    private func requireSessionToken() throws -> String {
        guard let token = Self.sessionToken, !token.isEmpty else {
            throw AIServiceError.signInRequired
        }
        return token
    }

    private func throwServerError(status: Int, data: Data) throws -> Never {
        if status == 401 {
            Self.clearSession()
            throw AIServiceError.signInRequired
        }
        struct ErrResp: Decodable { var error: String?; var detail: String?; var balance: Int? }
        if let decoded = try? JSONDecoder().decode(ErrResp.self, from: data) {
            if status == 402 || decoded.error == "insufficient_credits" {
                if let bal = decoded.balance { AppGroupStore.defaults.set(bal, forKey: "credits.balance") }
                throw AIServiceError.insufficientCredits
            }
            let detail = [decoded.error, decoded.detail].compactMap { $0 }.joined(separator: ": ")
            if !detail.isEmpty {
                throw AIServiceError.httpStatus(status, detail: detail)
            }
        }
        throw AIServiceError.httpStatus(status)
    }

    // MARK: - Auth

    /// POST /v1/auth/apple — verifies Apple identityToken against Apple's JWKS and returns an HMAC session token.
    public func authenticateWithApple(
        identityToken: String,
        rawNonce: String
    ) async throws -> (sessionToken: String, userId: String, balance: Int, creditsGranted: Int) {
        let base = try requireBaseURL()
        guard let url = URL(string: base + "/v1/auth/apple") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "identityToken": identityToken,
            "rawNonce": rawNonce,
        ])
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            struct ErrResp: Decodable { var error: String?; var detail: String? }
            if let decoded = try? JSONDecoder().decode(ErrResp.self, from: data) {
                let detail = [decoded.error, decoded.detail].compactMap { $0 }.joined(separator: ": ")
                throw AIServiceError.httpStatus(status, detail: detail.isEmpty ? "Apple sign-in failed" : detail)
            }
            throw AIServiceError.httpStatus(status)
        }
        struct Resp: Decodable {
            var sessionToken: String
            var userId: String
            var balance: Int
            var creditsGranted: Int?
        }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        KeychainStore.save(key: Self.sessionTokenKey, value: decoded.sessionToken)
        KeychainStore.save(key: Self.appleUserIdKey, value: decoded.userId)
        AppGroupStore.defaults.set(decoded.balance, forKey: "credits.balance")
        return (decoded.sessionToken, decoded.userId, decoded.balance, decoded.creditsGranted ?? 0)
    }

    /// DELETE /v1/auth/account — deletes user & transaction records on backend (Guideline 5.1.1(v)).
    public func deleteAccount() async throws {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let url = URL(string: base + "/v1/auth/account") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "DELETE"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { try throwServerError(status: status, data: data) }
        Self.clearSession()
    }

    // MARK: - AI Execution

    public func buildOrEditWidget(prompt: String, currentSpec: WidgetSpec?, availableSources: [String]) async throws -> WidgetBuildResult {
        try await buildOrEditWidget(prompt: prompt, currentSpec: currentSpec, availableSources: availableSources, onPhase: nil)
    }

    public func buildOrEditWidget(
        prompt: String,
        currentSpec: WidgetSpec?,
        availableSources: [String],
        onPhase: (@Sendable (Int, String?) -> Void)?
    ) async throws -> WidgetBuildResult {
        onPhase?(0, "Designing with Widget AI…")
        let isEdit = currentSpec != nil
        var primaryPayload: [String: Any] = [
            "tier": "builder",
            "mode": isEdit ? "edit" : "build",
            "isRepair": false,
            "prompt": prompt,
            "sources": availableSources,
        ]
        if let currentSpec {
            primaryPayload["currentSpecJson"] = AISystemPrompt.compactSpecJSON(currentSpec)
        }
        let raw = try await execute(payload: primaryPayload)
        onPhase?(1, "Putting your widget together…")
        do { return try WidgetJSONParser.parseBuildResult(raw, baseSpec: currentSpec, prompt: prompt) }
        catch {
            onPhase?(1, "Polishing the layout…")
            let diag = (error as? AIServiceError)?.diagnosticDescription ?? String(describing: error)
            let repairPayload: [String: Any] = [
                "tier": "builder",
                "mode": "repair",
                "isRepair": true,
                "prompt": prompt,
                "rawError": diag,
                "rawOutput": raw,
            ]
            let repaired = try await execute(payload: repairPayload)
            onPhase?(1, "Checking your widget…")
            return try WidgetJSONParser.parseBuildResult(repaired, baseSpec: currentSpec, prompt: prompt)
        }
    }

    public func summarizeRefresh(spec: WidgetSpec, rawSourcePayload: String) async throws -> WidgetSnapshot {
        let raw = try await execute(payload: [
            "tier": "refresh",
            "mode": "refresh",
            "widgetTitle": spec.title,
            "rawPayload": String(rawSourcePayload.prefix(4000)),
        ])
        return WidgetJSONParser.parseSnapshotPatch(raw, widgetId: spec.id)
    }

    private func execute(payload: [String: Any]) async throws -> String {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let url = URL(string: base + "/v1/ai/execute") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 45)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { try throwServerError(status: status, data: data) }
        struct Resp: Decodable { var content: String?; var remainingBalance: Int? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        if let bal = decoded.remainingBalance { AppGroupStore.defaults.set(bal, forKey: "credits.balance") }
        return decoded.content ?? ""
    }

    // MARK: - Credits & IAP

    /// GET /v1/credits/balance (authenticated via Bearer session JWT).
    public func fetchBalance() async throws -> Int {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let url = URL(string: base + "/v1/credits/balance") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { try throwServerError(status: status, data: data) }
        struct Resp: Decodable { var balance: Int }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        AppGroupStore.defaults.set(decoded.balance, forKey: "credits.balance")
        return decoded.balance
    }

    /// POST /v1/credits/verify-iap — server verifies StoreKit 2 JWS idempotently under the authenticated Apple Account.
    public func verifyIAP(jws: String) async throws -> Int {
        let base = try requireBaseURL()
        let token = try requireSessionToken()
        guard let url = URL(string: base + "/v1/credits/verify-iap") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["signedTransactionInfo": jws])
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { try throwServerError(status: status, data: data) }
        struct Resp: Decodable { var balance: Int? }
        let decoded = try JSONDecoder().decode(Resp.self, from: data)
        let bal = decoded.balance ?? 0
        AppGroupStore.defaults.set(bal, forKey: "credits.balance")
        return bal
    }
}

extension Data {
    var sha256: Data { Data(SHA256.hash(data: self)) }
}
