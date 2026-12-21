import Foundation

// LLD §6.5 — Stateless Streamable HTTP MCP client: JSON-RPC 2.0 POST, 8s timeout,
// NO persistent SSE. Injectable session enables URLProtocol-mocked unit tests.
public struct StreamableMCPClient: Sendable {
    public var session: URLSession
    public var timeout: TimeInterval
    public init(session: URLSession = .shared, timeout: TimeInterval = 8.0) {
        self.session = session; self.timeout = timeout
    }

    public func listTools(serverURL: String, token: String?) async throws -> [MCPToolDescriptor] {
        let body = #"{"jsonrpc":"2.0","id":"1","method":"tools/list","params":{}}"#
        let data = try await post(serverURL: serverURL, token: token, body: body)
        do {
            let decoded = try JSONDecoder().decode(MCPToolsListResponse.self, from: data)
            if let msg = decoded.error?.message { throw MCPError.transport("MCP error: \(msg)") }
            return decoded.tools
        } catch let e as MCPError { throw e }
        catch { throw MCPError.decoding(error.localizedDescription) }
    }

    public func callTool(serverURL: String, token: String?, toolName: String,
                         argumentsJSON: String = "{}", readOnly: Bool) async throws -> String {
        // Read-only policy blocks mutating tools BEFORE any HTTP call (LLD §6.5/§11.3).
        if readOnly && WidgetSpecValidator.isMutatingToolName(toolName) {
            throw MCPError.writeBlockedByReadOnlyPolicy(tool: toolName)
        }
        let body = "{\"jsonrpc\":\"2.0\",\"id\":\"2\",\"method\":\"tools/call\",\"params\":{\"name\":\"\(toolName)\",\"arguments\":\(argumentsJSON)}}"
        let data = try await post(serverURL: serverURL, token: token, body: body)
        let text = String(data: data, encoding: .utf8) ?? ""
        // Truncate to 4,000 chars to stay well under the ~30MB WidgetKit budget.
        return String(text.prefix(4000))
    }

    public func callTool(descriptor: MCPToolDescriptor, serverURL: String, token: String?, readOnly: Bool) async throws -> String {
        if readOnly && descriptor.isWrite { throw MCPError.writeBlockedByReadOnlyPolicy(tool: descriptor.name) }
        return try await callTool(serverURL: serverURL, token: token, toolName: descriptor.name, readOnly: readOnly)
    }

    private func post(serverURL: String, token: String?, body: String) async throws -> Data {
        guard let url = URL(string: serverURL) else { throw MCPError.transport("Invalid MCP server URL") }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token, !token.isEmpty { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        req.httpBody = Data(body.utf8)
        do {
            let (data, response) = try await session.data(for: req)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw MCPError.httpStatus(http.statusCode)
            }
            if data.isEmpty { throw MCPError.emptyResponse }
            return data
        } catch let e as MCPError { throw e }
        catch { throw MCPError.transport((error as? URLError).map { "Network error: \($0.localizedDescription)" } ?? error.localizedDescription) }
    }
}
