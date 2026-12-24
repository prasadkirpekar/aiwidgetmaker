import Foundation
import SharedKit

public struct MCPCreatedImport: Decodable, Sendable {
    public let id: String
    public let title: String
    public let editToken: String
    public let importURL: String
    public let expiresAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case editToken = "edit_token"
        case importURL = "import_url"
        case expiresAt = "expires_at"
    }

    public init(id: String, title: String, editToken: String, importURL: String, expiresAt: String) {
        self.id = id
        self.title = title
        self.editToken = editToken
        self.importURL = importURL
        self.expiresAt = expiresAt
    }
}

public struct MCPImportPayload: Sendable {
    public let id: String
    public let type: String
    public let title: String
    public let spec: WidgetSpec?
    public let initialState: WidgetState?
    public let legacyPayload: LegacyV1WidgetPayload?
    public let expiresAt: String?

    public init(
        id: String,
        type: String = "widget",
        title: String,
        spec: WidgetSpec? = nil,
        initialState: WidgetState? = nil,
        legacyPayload: LegacyV1WidgetPayload? = nil,
        expiresAt: String? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.spec = spec
        self.initialState = initialState
        self.legacyPayload = legacyPayload
        self.expiresAt = expiresAt
    }
}

public enum MCPImportError: LocalizedError, Equatable {
    case invalidID
    case notFound
    case expired
    case invalidPayload
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .invalidID: return "That widget link doesn't look right."
        case .notFound: return "We couldn't find that shared widget."
        case .expired: return "That widget link expired after 24 hours. Ask ChatGPT, Claude, or Gemini for a new link."
        case .invalidPayload: return "That widget couldn't be opened safely."
        case .network(let message): return message
        }
    }
}

public enum MCPImportService {
    public static let mcpEndpointURL = "https://aiwidgetmaker.app/mcp"
    public static let chatgptConnectURL = "https://aiwidgetmaker.app/chatgpt"
    public static let claudeConnectURL = "https://aiwidgetmaker.app/claude"
    public static let geminiConnectURL = "https://aiwidgetmaker.app/gemini"
    public static let importsBaseURL = "https://api.aiwidgetmaker.app/v1/imports"

    public static func create(
        title: String,
        spec: WidgetSpec,
        initialState: WidgetState
    ) async throws -> MCPCreatedImport {
        guard let url = URL(string: importsBaseURL) else {
            throw MCPImportError.network("Couldn't reach AI Widget Maker right now.")
        }
        let specData = try JSONCoders.isoEncoder.encode(spec)
        let stateData = try JSONCoders.isoEncoder.encode(initialState)
        guard let specStr = String(data: specData, encoding: .utf8),
              let stateStr = String(data: stateData, encoding: .utf8) else {
            throw MCPImportError.invalidPayload
        }

        let payload: [String: String] = [
            "title": title,
            "spec_json": specStr,
            "initial_snapshot_json": stateStr,
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw MCPImportError.network("Couldn't reach AI Widget Maker. Check your connection and try again.")
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw MCPImportError.network("Couldn't prepare an edit link right now.")
        }
        guard let created = try? JSONCoders.decoder.decode(MCPCreatedImport.self, from: data) else {
            throw MCPImportError.invalidPayload
        }
        return created
    }

    public static func fetch(id: String) async throws -> MCPImportPayload {
        let trimmed = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidID(trimmed),
              let url = URL(string: "\(importsBaseURL)/\(trimmed)") else {
            throw MCPImportError.invalidID
        }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: req)
        } catch {
            throw MCPImportError.network("Couldn't reach AI Widget Maker. Check your connection and try again.")
        }

        if let http = response as? HTTPURLResponse {
            switch http.statusCode {
            case 200: break
            case 400: throw MCPImportError.invalidID
            case 404: throw MCPImportError.notFound
            case 410: throw MCPImportError.expired
            default: throw MCPImportError.network("Couldn't load that widget right now. Please try again.")
            }
        }

        return try decodePayload(from: data)
    }

    public static func isValidID(_ raw: String) -> Bool {
        guard raw.count >= 4, raw.count <= 64 else { return false }
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-")
        return raw.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    static func decodePayload(from data: Data) throws -> MCPImportPayload {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = obj["id"] as? String,
              let specObj = obj["spec"] as? [String: Any] else {
            throw MCPImportError.invalidPayload
        }

        let specData = try JSONSerialization.data(withJSONObject: specObj)
        let title = (obj["title"] as? String) ?? (specObj["title"] as? String) ?? "Imported Widget"
        let type = (obj["type"] as? String) ?? "widget"
        let expiresAt = obj["expiresAt"] as? String

        if let spec = try? JSONCoders.isoDecoder.decode(WidgetSpec.self, from: specData) {
            var state: WidgetState?
            if let snapObj = obj["initialSnapshot"] as? [String: Any],
               let snapData = try? JSONSerialization.data(withJSONObject: snapObj),
               let decoded = try? JSONCoders.isoDecoder.decode(WidgetState.self, from: snapData) {
                state = decoded.reconciled(with: spec)
            }
            return MCPImportPayload(
                id: id,
                type: type,
                title: title,
                spec: spec,
                initialState: state,
                expiresAt: expiresAt
            )
        }

        let snapData = (obj["initialSnapshot"] as? [String: Any]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        if let legacy = LegacyV1WidgetPayload.detect(idFallback: id, titleFallback: title, specData: specData, snapshotData: snapData) {
            return MCPImportPayload(
                id: id,
                type: type,
                title: title,
                legacyPayload: legacy,
                expiresAt: expiresAt
            )
        }
        throw MCPImportError.invalidPayload
    }
}
