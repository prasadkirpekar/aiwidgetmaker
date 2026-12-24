import XCTest
@testable import AIWidgetMaker
import SharedKit

final class M6SourcesTests: XCTestCase {
    func testRESTTokenClientQueryAndHeaderAuthAndHTTPSGuard() throws {
        let queryReq = try RESTTokenClient.buildRequest(
            urlString: "https://api.odpt.org/api/v4/odpt:TrainInformation?odpt:operator=odpt.Operator:TokyoMetro",
            authHeader: "query:acl:consumerKey",
            token: "SECRET_TOKEN_123"
        )
        let comps = URLComponents(url: queryReq.url!, resolvingAgainstBaseURL: false)
        XCTAssertEqual(comps?.queryItems?.first(where: { $0.name == "acl:consumerKey" })?.value, "SECRET_TOKEN_123")
        XCTAssertEqual(comps?.queryItems?.first(where: { $0.name == "odpt:operator" })?.value, "odpt.Operator:TokyoMetro")
        XCTAssertNil(queryReq.value(forHTTPHeaderField: "Authorization"))

        let bearerReq = try RESTTokenClient.buildRequest(
            urlString: "https://api.example.com/v1/status",
            authHeader: "Authorization: Bearer",
            token: "TOK"
        )
        XCTAssertEqual(bearerReq.value(forHTTPHeaderField: "Authorization"), "Bearer TOK")

        let customReq = try RESTTokenClient.buildRequest(
            urlString: "https://api.example.com/v1/status",
            authHeader: "X-API-Key",
            token: "K1"
        )
        XCTAssertEqual(customReq.value(forHTTPHeaderField: "X-API-Key"), "K1")

        XCTAssertThrowsError(try RESTTokenClient.buildRequest(
            urlString: "http://insecure.example.com/v1/status",
            authHeader: "",
            token: nil
        ))
    }

    func testRESTTokenClientPostBodyAndMultipleQueryParams() throws {
        let req = try RESTTokenClient.buildRequest(
            urlString: "https://api.example.com/v1/query",
            authHeader: "X-Client-Id",
            token: "CLIENT_1",
            httpMethod: "post",
            queryParams: [
                RESTQueryParam(name: "line", value: "tozai", isSecret: false),
                RESTQueryParam(name: "api_key", value: "SECRET_2", isSecret: true),
                RESTQueryParam(name: "   ", value: "ignored", isSecret: false),
            ],
            requestBody: "{\"limit\":5}"
        )
        XCTAssertEqual(req.httpMethod, "POST")
        XCTAssertEqual(req.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(req.value(forHTTPHeaderField: "X-Client-Id"), "CLIENT_1")
        XCTAssertEqual(String(data: req.httpBody ?? Data(), encoding: .utf8), "{\"limit\":5}")
        let comps = URLComponents(url: req.url!, resolvingAgainstBaseURL: false)
        XCTAssertEqual(comps?.queryItems?.first(where: { $0.name == "line" })?.value, "tozai")
        XCTAssertEqual(comps?.queryItems?.first(where: { $0.name == "api_key" })?.value, "SECRET_2")
        XCTAssertEqual(comps?.queryItems?.count, 2)

        // Legacy SharedDataSourceConfig JSON without new fields decodes with defaults.
        let legacyJSON = #"{"id":"src_old","kind":"REST API","name":"Legacy","url":"https://api.example.com"}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(SharedDataSourceConfig.self, from: legacyJSON)
        XCTAssertEqual(decoded.httpMethod, "GET")
        XCTAssertTrue(decoded.queryParams.isEmpty)
        XCTAssertNil(decoded.requestBody)
    }

    func testJSONPathExtractorHandlesBracketQuotedColonAndDotKeys() throws {
        let json = """
        [
          {
            "odpt:delay": 180,
            "a.b": { "c": "Delayed" },
            "items": [{ "title": "Tozai" }, { "title": "Ginza" }]
          }
        ]
        """.data(using: .utf8)!

        XCTAssertEqual(JSONPathExtractor.extractField("$[0]['odpt:delay']", jsonData: json), .number(180))
        XCTAssertEqual(JSONPathExtractor.extractField("$[0]['a.b'].c", jsonData: json), .text("Delayed"))
        XCTAssertEqual(JSONPathExtractor.extractField("$[0].items[*].title", jsonData: json), .list(["Tozai", "Ginza"]))
    }

    func testLocalFieldInferrerAndKeySanitization() throws {
        XCTAssertEqual(CustomSourceFieldMapping.sanitizeKeyName("odpt:delay"), "delay")
        XCTAssertEqual(CustomSourceFieldMapping.sanitizeKeyName("train-info status"), "trainInfoStatus")
        XCTAssertEqual(CustomSourceFieldMapping.sanitizeKeyName("123bad"), "f_123bad")

        let odptData = """
        [{"odpt:delay": 60, "odpt:status": "Minor", "acl:consumerKey": "hide-me"}]
        """.data(using: .utf8)!
        let restInferred = DataSourceFieldInferrer.inferLocally(
            kind: .restAPI,
            data: odptData,
            rssFeed: nil,
            tools: [],
            readOnly: true
        )
        XCTAssertTrue(restInferred.fields.contains(where: { $0.path == "$[0]['odpt:delay']" && $0.type == .number }))
        XCTAssertFalse(restInferred.fields.contains(where: { $0.path.contains("consumerKey") }))
        XCTAssertFalse(restInferred.compactSample.contains("hide-me"))

        let rssXML = "<rss><channel><title>HN</title><item><title>Hello</title></item></channel></rss>".data(using: .utf8)!
        let rssInferred = DataSourceFieldInferrer.inferLocally(kind: .rss, data: rssXML, rssFeed: nil, tools: [], readOnly: true)
        XCTAssertTrue(rssInferred.fields.contains(where: { $0.name == "feedTitle" && $0.samplePreview == "HN" }))

        let tools = [
            MCPToolDescriptor(name: "get_open_prs", description: "List PRs", readOnlyHint: true),
            MCPToolDescriptor(name: "rerun_failed_jobs", description: "Rerun CI", readOnlyHint: false),
        ]
        let mcpRO = DataSourceFieldInferrer.inferLocally(kind: .remoteMCP, data: nil, rssFeed: nil, tools: tools, readOnly: true)
        XCTAssertTrue(mcpRO.writes.isEmpty)
        let mcpRW = DataSourceFieldInferrer.inferLocally(kind: .remoteMCP, data: nil, rssFeed: nil, tools: tools, readOnly: false)
        XCTAssertEqual(mcpRW.writes.map { $0.name }, ["rerun_failed_jobs"])
    }

    func testCapabilityReporterIncludesServerWeatherFieldsAndWritesOnlyWhenReadWrite() {
        let ep = RemoteEndpoint(
            id: "src_gh_mcp",
            name: "GitHub MCP",
            url: "https://secret.example.com/mcp",
            authHeader: "Authorization: Bearer",
            tokenMask: "Saved securely",
            readOnly: false,
            enabled: true,
            tools: ["get_open_prs", "rerun_failed_jobs"],
            testStatus: "Connected",
            kind: .remoteMCP,
            toolDescriptors: [],
            sampleResponse: "{\"secret\":\"never-sent\"}",
            sampleSchema: [],
            sampleCapturedAt: Date(),
            fields: [
                CustomSourceFieldMapping(name: "openPrs", type: .number, path: "$.openPrs", tool: "get_open_prs", enabled: true),
                CustomSourceFieldMapping(name: "ignored", type: .text, path: "$.ignored", tool: "get_open_prs", enabled: false),
            ],
            writes: [SourceManifestWrite(name: "rerun_failed_jobs", description: "Re-run failed CI")]
        )
        let caps = CapabilityReporter.current(
            nativeSources: [NativeSource(id: "ns-weather", name: "Weather", tech: "Server", enabled: true)],
            remoteEndpoints: [ep],
            excludedSourceIds: []
        )
        XCTAssertEqual(caps.sources["weather"], "available")
        XCTAssertEqual(caps.custom.count, 1)
        XCTAssertEqual(caps.custom[0].fields.map(\.name), ["openPrs"])
        XCTAssertEqual(caps.custom[0].writes?.map(\.name), ["rerun_failed_jobs"])
    }

    func testWidgetDataRefresherResolvesRenamedCustomFieldMapping() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [M6MockURLProtocol.self]
        M6MockURLProtocol.handler = { req in
            let body = """
            [{"odpt:delay": 240, "odpt:trainInformationStatus": "Major Delay"}]
            """.data(using: .utf8)!
            let resp = HTTPURLResponse(url: req.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (resp, body)
        }
        defer { M6MockURLProtocol.handler = nil }

        let customSource = SharedDataSourceConfig(
            id: "src_odpt",
            kind: .restAPI,
            name: "Tokyo ODPT",
            url: "https://api.odpt.org/api/v4/odpt:TrainInformation",
            authHeader: "query:acl:consumerKey",
            readOnly: true,
            enabled: true,
            fields: [
                CustomSourceFieldMapping(name: "delaySeconds", type: .number, path: "$[0]['odpt:delay']", enabled: true),
                CustomSourceFieldMapping(name: "lineStatus", type: .text, path: "$[0]['odpt:trainInformationStatus']", enabled: true),
            ]
        )

        let spec = WidgetSpec(
            id: "w-odpt-test",
            title: "Tozai Live",
            family: .medium,
            style: WidgetStyle(theme: .cobalt),
            state: [
                .number(key: "delaySec", initial: 0, min: 0, max: 3600, from: WidgetStateFrom(source: "odpt", field: "delaySeconds")),
                .text(key: "status", initial: "Unknown", from: WidgetStateFrom(source: "odpt", field: "lineStatus")),
            ],
            sources: [WidgetSourceDecl(id: "odpt", kind: "src_odpt", refresh: .fifteenMin)],
            layout: WidgetLayout(shell: .heroMetric, slots: WidgetLayoutSlots(primary: .text("{delaySec}s · {status}", style: .metric)))
        )

        let initial = WidgetRuntime.initialState(for: spec, widgetId: spec.id)
        let refresher = WidgetDataRefresher(session: URLSession(configuration: config))
        let result = await refresher.refresh(spec: spec, state: initial, isWidgetExtension: false, sources: [customSource])
        XCTAssertEqual(result.state.values["delaySec"], .number(240))
        XCTAssertEqual(result.state.values["status"], .text("Major Delay"))
    }
}

private final class M6MockURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (resp, data) = try handler(request)
            client?.urlProtocol(self, didReceive: resp, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
