import XCTest
@testable import SharedKit

final class MockURLProtocol: URLProtocol {
    static var requestCount = 0
    static var responseData = Data()
    static var statusCode = 200
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        Self.requestCount += 1
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.statusCode, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseData)
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class StreamableMCPClientTests: XCTestCase {
    private func makeClient() -> StreamableMCPClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        return StreamableMCPClient(session: URLSession(configuration: config))
    }

    func testToolsListParsesFourTools() async throws {
        // NOTE: no secrets appear in tool names; payload mirrors htmlUI seed tools.
        let json = """
        {"jsonrpc":"2.0","id":"1","result":{"tools":[
          {"name":"list_calendar_events","description":"List events","annotations":{"readOnlyHint":true}},
          {"name":"get_repo_prs","description":"Open PRs","annotations":{"readOnlyHint":true}},
          {"name":"query_notion_db","description":"Query db","annotations":{"readOnlyHint":true}},
          {"name":"get_deploy_status","description":"Deploy","annotations":{"readOnlyHint":true}}
        ]}}
        """
        MockURLProtocol.responseData = Data(json.utf8)
        MockURLProtocol.requestCount = 0
        let tools = try await makeClient().listTools(serverURL: "https://mcp.example.dev/mcp", token: "test-token")
        XCTAssertEqual(tools.map(\.name), ["list_calendar_events", "get_repo_prs", "query_notion_db", "get_deploy_status"])
        XCTAssertTrue(tools.allSatisfy { $0.readOnlyHint == true })
        XCTAssertEqual(MockURLProtocol.requestCount, 1)
    }

    func testReadOnlyBlocksDeleteToolBeforeNetwork() async {
        MockURLProtocol.requestCount = 0
        let client = makeClient()
        do {
            _ = try await client.callTool(serverURL: "https://mcp.example.dev/mcp", token: "t", toolName: "delete_issue", readOnly: true)
            XCTFail("expected writeBlockedByReadOnlyPolicy")
        } catch let e as MCPError {
            XCTAssertEqual(e, MCPError.writeBlockedByReadOnlyPolicy(tool: "delete_issue"))
        } catch {
            XCTFail("unexpected error: \(error)")
        }
        XCTAssertEqual(MockURLProtocol.requestCount, 0, "No HTTP call may be sent for a blocked write")
    }

    func testReadOnlyHintFalseDescriptorBlocked() async {
        let descriptor = MCPToolDescriptor(name: "custom_op", readOnlyHint: false)
        do {
            _ = try await makeClient().callTool(descriptor: descriptor, serverURL: "https://mcp.example.dev/mcp", token: "t", readOnly: true)
            XCTFail("expected writeBlockedByReadOnlyPolicy")
        } catch let e as MCPError {
            XCTAssertEqual(e, MCPError.writeBlockedByReadOnlyPolicy(tool: "custom_op"))
        } catch {
            XCTFail("unexpected error: \(error)")
        }
    }
}
