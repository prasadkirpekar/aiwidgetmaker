import Foundation

public enum RemoteSourceKind: String, CaseIterable, Codable, Sendable, Hashable {
    case restAPI = "REST API"
    case rss = "RSS Feed"
    case remoteMCP = "Remote MCP"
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
    public var readOnly: Bool
    public var enabled: Bool
    public var tools: [MCPToolDescriptor]
    public var sampleResponse: String?
    public var sampleSchema: [String]
    public var sampleCapturedAt: Date?

    public init(
        id: String,
        kind: RemoteSourceKind,
        name: String,
        url: String,
        authHeader: String = "",
        readOnly: Bool = true,
        enabled: Bool = true,
        tools: [MCPToolDescriptor] = [],
        sampleResponse: String? = nil,
        sampleSchema: [String] = [],
        sampleCapturedAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.url = url
        self.authHeader = authHeader
        self.readOnly = readOnly
        self.enabled = enabled
        self.tools = tools
        self.sampleResponse = sampleResponse
        self.sampleSchema = sampleSchema
        self.sampleCapturedAt = sampleCapturedAt
    }
}
