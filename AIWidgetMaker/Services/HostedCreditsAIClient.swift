import Foundation
import CryptoKit
import SharedKit

// Account session, balance, and StoreKit verification client (Widget Engine v2).
// Generation lives in WidgetGenerationClient (/v1/generate & /v1/generate/continue).
public struct HostedCreditsAIClient: Sendable {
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

    /// POST /v1/auth/session — platform-neutral identity exchange returning an account session JWT.
    public func authenticateWithApple(
        identityToken: String,
        rawNonce: String
    ) async throws -> (sessionToken: String, userId: String, balance: Int, creditsGranted: Int) {
        let base = try requireBaseURL()
        guard let url = URL(string: base + "/v1/auth/session") else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "provider": "apple",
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
