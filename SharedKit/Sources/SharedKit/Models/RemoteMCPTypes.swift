import Foundation

// LLD §6.5 — Stateless Streamable HTTP MCP: JSON-RPC 2.0 over POST (no SSE).
public struct MCPToolDescriptor: Codable, Equatable, Sendable, Identifiable {
    public var name: String
    public var description: String?
    public var inputSchemaJSON: String?
    public var readOnlyHint: Bool?
    public var id: String { name }

    public init(name: String, description: String? = nil, inputSchemaJSON: String? = nil, readOnlyHint: Bool? = nil) {
        self.name = name; self.description = description; self.inputSchemaJSON = inputSchemaJSON; self.readOnlyHint = readOnlyHint
    }

    /// Mutating-name heuristic from LLD §6.5 (create_/update_/delete_/post_/send_/write_/mutate_).
    public static func isMutatingToolName(_ name: String) -> Bool {
        let prefixes = ["create_", "update_", "delete_", "post_", "send_", "write_", "mutate_"]
        let lower = name.lowercased()
        return prefixes.contains { lower.hasPrefix($0) }
    }
    public var looksMutating: Bool { Self.isMutatingToolName(name) }
    public var isWrite: Bool { readOnlyHint == false || looksMutating }
}

public struct MCPAnnotations: Codable, Equatable, Sendable {
    public var readOnlyHint: Bool?
    public init(readOnlyHint: Bool? = nil) { self.readOnlyHint = readOnlyHint }
}

public struct MCPToolsListResponse: Codable, Equatable, Sendable {
    public var jsonrpc: String
    public var id: String?
    public var result: Result?
    public var error: MCPErrorPayload?
    public struct Result: Codable, Equatable, Sendable {
        public var tools: [RawTool]
    }
    public struct RawTool: Codable, Equatable, Sendable {
        public var name: String
        public var description: String?
        public var inputSchema: JSONValue?
        public var annotations: MCPAnnotations?
        enum CodingKeys: String, CodingKey { case name, description, inputSchema, annotations }
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            name = try c.decode(String.self, forKey: .name)
            description = try c.decodeIfPresent(String.self, forKey: .description)
            annotations = try c.decodeIfPresent(MCPAnnotations.self, forKey: .annotations)
            inputSchema = try c.decodeIfPresent(JSONValue.self, forKey: .inputSchema)
        }
        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(name, forKey: .name)
            try c.encodeIfPresent(description, forKey: .description)
            try c.encodeIfPresent(annotations, forKey: .annotations)
            try c.encodeIfPresent(inputSchema, forKey: .inputSchema)
        }
    }
    public struct MCPErrorPayload: Codable, Equatable, Sendable {
        public var code: Int?
        public var message: String?
    }
    public var tools: [MCPToolDescriptor] {
        (result?.tools ?? []).map {
            MCPToolDescriptor(name: $0.name, description: $0.description,
                              inputSchemaJSON: $0.inputSchema.map { String(data: (try? JSONEncoder().encode($0)) ?? Data(), encoding: .utf8) ?? "" },
                              readOnlyHint: $0.annotations?.readOnlyHint)
        }
    }
}

/// Minimal tolerant JSON value (inputSchema is opaque to us).
public enum JSONValue: Codable, Equatable, Sendable {
    case string(String), number(Double), bool(Bool), null
    case array([JSONValue]), object([String: JSONValue])
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else if let o = try? c.decode([String: JSONValue].self) { self = .object(o) }
        else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid JSONValue") }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let s): try c.encode(s)
        case .number(let n): try c.encode(n)
        case .bool(let b): try c.encode(b)
        case .null: try c.encodeNil()
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }
}

public enum MCPError: Error, Equatable, Sendable {
    case writeBlockedByReadOnlyPolicy(tool: String)
    case httpStatus(Int)
    case transport(String)
    case decoding(String)
    case emptyResponse
}
