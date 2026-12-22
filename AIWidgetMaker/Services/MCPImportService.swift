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
    public let spec: WidgetSpec
    public let initialSnapshot: WidgetSnapshot?
    public let expiresAt: String?

    public init(
        id: String,
        type: String = "widget",
        title: String,
        spec: WidgetSpec,
        initialSnapshot: WidgetSnapshot? = nil,
        expiresAt: String? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.spec = spec
        self.initialSnapshot = initialSnapshot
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
        case .invalidID:
            return "That widget link doesn't look right."
        case .notFound:
            return "We couldn't find that shared widget."
        case .expired:
            return "That widget link expired after 24 hours. Ask ChatGPT, Claude, or Gemini for a new link."
        case .invalidPayload:
            return "That widget couldn't be opened safely."
        case .network(let message):
            return message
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
        initialSnapshot: WidgetSnapshot
    ) async throws -> MCPCreatedImport {
        guard let url = URL(string: importsBaseURL) else {
            throw MCPImportError.network("Couldn't reach AI Widget Maker right now.")
        }
        let specData = try JSONCoders.isoEncoder.encode(spec)
        let snapData = try JSONCoders.isoEncoder.encode(initialSnapshot)
        guard let specStr = String(data: specData, encoding: .utf8),
              let snapStr = String(data: snapData, encoding: .utf8) else {
            throw MCPImportError.invalidPayload
        }

        let payload: [String: String] = [
            "title": title,
            "spec_json": specStr,
            "initial_snapshot_json": snapStr,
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
            case 200:
                break
            case 400:
                throw MCPImportError.invalidID
            case 404:
                throw MCPImportError.notFound
            case 410:
                throw MCPImportError.expired
            default:
                throw MCPImportError.network("Couldn't load that widget right now. Please try again.")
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
        let decoder = JSONCoders.isoDecoder
        guard let wire = try? decoder.decode(WireEnvelope.self, from: data),
              let specObj = wire.spec else {
            throw MCPImportError.invalidPayload
        }

        let specData = try JSONSerialization.data(withJSONObject: specObj.foundationValue)
        let spec: WidgetSpec
        do {
            spec = try WidgetSpecMigrator.decode(specData, using: decoder)
        } catch {
            throw MCPImportError.invalidPayload
        }

        var snapshot: WidgetSnapshot?
        if let snapObj = wire.initialSnapshot?.foundationValue as? [String: Any], !snapObj.isEmpty {
            var enriched = snapObj
            if enriched["widgetId"] == nil {
                enriched["widgetId"] = spec.id
            }
            if let snapData = try? JSONSerialization.data(withJSONObject: enriched),
               let parsed = try? decoder.decode(WidgetSnapshot.self, from: snapData) {
                snapshot = parsed
            }
        }

        return MCPImportPayload(
            id: wire.id,
            type: wire.type ?? "widget",
            title: wire.title ?? spec.title,
            spec: spec,
            initialSnapshot: snapshot,
            expiresAt: wire.expiresAt
        )
    }
}

private struct WireEnvelope: Decodable {
    let id: String
    let type: String?
    let title: String?
    let spec: AnyCodableValue?
    let initialSnapshot: AnyCodableValue?
    let expiresAt: String?
}

private enum AnyCodableValue: Decodable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([AnyCodableValue])
    case object([String: AnyCodableValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let b = try? container.decode(Bool.self) {
            self = .bool(b)
        } else if let n = try? container.decode(Double.self) {
            self = .number(n)
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let a = try? container.decode([AnyCodableValue].self) {
            self = .array(a)
        } else if let o = try? container.decode([String: AnyCodableValue].self) {
            self = .object(o)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
        }
    }

    var foundationValue: Any {
        switch self {
        case .string(let s): return s
        case .number(let n): return n
        case .bool(let b): return b
        case .array(let a): return a.map(\.foundationValue)
        case .object(let o): return o.mapValues(\.foundationValue)
        case .null: return NSNull()
        }
    }
}
