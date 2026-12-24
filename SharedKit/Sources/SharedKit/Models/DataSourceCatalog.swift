import Foundation

public enum RemoteSourceKind: String, CaseIterable, Codable, Sendable, Hashable {
    case restAPI = "REST API"
    case rss = "RSS Feed"
    case remoteMCP = "Remote MCP"
    case shortcut = "Apple Shortcut"
}

/// Typed field mapping confirmed by the user (or inferred by `/v1/sources/infer`)
/// for a custom REST, RSS, MCP, or Apple Shortcut data source.
public struct CustomSourceFieldMapping: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var type: WidgetStateType
    public var path: String
    public var tool: String?
    public var samplePreview: String?
    public var enabled: Bool

    public init(
        id: String? = nil,
        name: String,
        type: WidgetStateType,
        path: String,
        tool: String? = nil,
        samplePreview: String? = nil,
        enabled: Bool = true
    ) {
        self.id = id ?? "\(path):\(tool ?? ""):\(name)"
        self.name = name
        self.type = type
        self.path = path
        self.tool = tool
        self.samplePreview = samplePreview
        self.enabled = enabled
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, type, path, tool, samplePreview, enabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedName = try c.decode(String.self, forKey: .name)
        let decodedPath = try c.decodeIfPresent(String.self, forKey: .path) ?? "$"
        let decodedTool = try c.decodeIfPresent(String.self, forKey: .tool)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? "\(decodedPath):\(decodedTool ?? ""):\(decodedName)"
        name = decodedName
        type = try c.decode(WidgetStateType.self, forKey: .type)
        path = decodedPath
        tool = decodedTool
        samplePreview = try c.decodeIfPresent(String.self, forKey: .samplePreview)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
    }

    /// Sanitizes any raw key or JSON property name into a valid `KeySchema` identifier
    /// matching `^[a-zA-Z][a-zA-Z0-9_]{0,31}$`.
    public static func sanitizeKeyName(_ raw: String, fallbackIndex: Int = 1) -> String {
        let afterColon = raw.contains(":") ? String(raw.split(separator: ":").last ?? Substring(raw)) : raw
        let segments = afterColon
            .map { ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : " " }
        let words = String(segments)
            .split(whereSeparator: { $0.isWhitespace })
            .map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "_")) }
            .filter { !$0.isEmpty }

        var joined = ""
        if words.isEmpty {
            joined = "field\(fallbackIndex)"
        } else {
            for (idx, word) in words.enumerated() {
                if idx == 0 {
                    joined += word.prefix(1).lowercased() + word.dropFirst()
                } else {
                    joined += word.prefix(1).uppercased() + word.dropFirst()
                }
            }
        }
        joined = joined.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
        if joined.isEmpty || !(joined.first?.isLetter == true) {
            joined = "f_\(joined.isEmpty ? "\(fallbackIndex)" : joined)"
        }
        if joined.count > 32 {
            joined = String(joined.prefix(32))
        }
        return joined
    }

    public static func dedupe(_ fields: [CustomSourceFieldMapping]) -> [CustomSourceFieldMapping] {
        var used = Set<String>()
        return fields.enumerated().map { idx, field in
            var f = field
            let base = sanitizeKeyName(field.name, fallbackIndex: idx + 1)
            var candidate = base
            var suffix = 2
            while used.contains(candidate) && suffix < 99 {
                let sfx = "\(suffix)"
                candidate = String(base.prefix(32 - sfx.count)) + sfx
                suffix += 1
            }
            used.insert(candidate)
            f.name = candidate
            return f
        }
    }
}

public struct RESTQueryParam: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var value: String
    public var isSecret: Bool

    public init(id: String = UUID().uuidString, name: String = "", value: String = "", isSecret: Bool = false) {
        self.id = id
        self.name = name
        self.value = value
        self.isSecret = isSecret
    }
}

/// Compact App Group mirror of configured external data sources so both the main
/// app (SwiftData + Studio AI context) and the WidgetKit extension (no SwiftData)
/// can inspect endpoints, schemas, and MCP tool metadata seamlessly.
public struct SharedDataSourceConfig: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var kind: RemoteSourceKind
    public var name: String
    public var url: String
    public var authHeader: String
    public var httpMethod: String
    public var queryParams: [RESTQueryParam]
    public var requestBody: String?
    public var readOnly: Bool
    public var enabled: Bool
    public var tools: [MCPToolDescriptor]
    public var sampleResponse: String?
    public var sampleSchema: [String]
    public var sampleCapturedAt: Date?
    public var fields: [CustomSourceFieldMapping]
    public var writes: [SourceManifestWrite]

    private enum CodingKeys: String, CodingKey {
        case id, kind, name, url, authHeader, httpMethod, queryParams, requestBody, readOnly, enabled, tools, sampleResponse, sampleSchema, sampleCapturedAt, fields, writes
    }

    public init(
        id: String,
        kind: RemoteSourceKind,
        name: String,
        url: String,
        authHeader: String = "",
        httpMethod: String = "GET",
        queryParams: [RESTQueryParam] = [],
        requestBody: String? = nil,
        readOnly: Bool = true,
        enabled: Bool = true,
        tools: [MCPToolDescriptor] = [],
        sampleResponse: String? = nil,
        sampleSchema: [String] = [],
        sampleCapturedAt: Date? = nil,
        fields: [CustomSourceFieldMapping] = [],
        writes: [SourceManifestWrite] = []
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.url = url
        self.authHeader = authHeader
        self.httpMethod = httpMethod
        self.queryParams = queryParams
        self.requestBody = requestBody
        self.readOnly = readOnly
        self.enabled = enabled
        self.tools = tools
        self.sampleResponse = sampleResponse
        self.sampleSchema = sampleSchema
        self.sampleCapturedAt = sampleCapturedAt
        self.fields = fields
        self.writes = writes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        kind = try c.decode(RemoteSourceKind.self, forKey: .kind)
        name = try c.decode(String.self, forKey: .name)
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        authHeader = try c.decodeIfPresent(String.self, forKey: .authHeader) ?? ""
        httpMethod = try c.decodeIfPresent(String.self, forKey: .httpMethod) ?? "GET"
        queryParams = try c.decodeIfPresent([RESTQueryParam].self, forKey: .queryParams) ?? []
        requestBody = try c.decodeIfPresent(String.self, forKey: .requestBody)
        readOnly = try c.decodeIfPresent(Bool.self, forKey: .readOnly) ?? true
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        tools = try c.decodeIfPresent([MCPToolDescriptor].self, forKey: .tools) ?? []
        sampleResponse = try c.decodeIfPresent(String.self, forKey: .sampleResponse)
        sampleSchema = try c.decodeIfPresent([String].self, forKey: .sampleSchema) ?? []
        sampleCapturedAt = try c.decodeIfPresent(Date.self, forKey: .sampleCapturedAt)
        fields = try c.decodeIfPresent([CustomSourceFieldMapping].self, forKey: .fields) ?? []
        writes = try c.decodeIfPresent([SourceManifestWrite].self, forKey: .writes) ?? []
    }
}
