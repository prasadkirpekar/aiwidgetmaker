import Foundation

/// Manifest-driven data-source refresher for Widget Engine v2.
/// Populates `state.values[decl.key]` for every `stateDecl` with `from: { source, field }`.
public struct WidgetDataRefresher: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func refresh(
        spec: WidgetSpec,
        state: WidgetState,
        isWidgetExtension: Bool,
        sources: [SharedDataSourceConfig]? = nil
    ) async -> (state: WidgetState, healthLocked: Bool) {
        var next = state.reconciled(with: spec)
        next.widgetId = spec.id
        var healthLocked = false
        var anyUpdated = false

        let catalog = sources ?? AppGroupStore.shared.loadSources()
        let declaredSources = spec.sources ?? []
        var fetchedBySourceId: [String: [String: StateValue]] = [:]
        var rawDataBySourceId: [String: (kind: RemoteSourceKind, data: Data)] = [:]
        var customConfigBySourceId: [String: SharedDataSourceConfig] = [:]
        var mcpToolCache: [String: Data] = [:]

        for src in declaredSources {
            switch src.kind {
            case "calendar":
                if let fields = await EventKitSnapshotReader().readCalendarFields(requestIfNeeded: false) {
                    fetchedBySourceId[src.id] = fields
                }
            case "reminders":
                if let fields = await EventKitSnapshotReader().readReminderFields(requestIfNeeded: false) {
                    fetchedBySourceId[src.id] = fields
                }
            case "health":
                do {
                    let goal: Int = {
                        if case .number(let n) = next.values["stepGoal"] { return Int(n) }
                        if case .number(let n) = next.values["goal"] { return Int(n) }
                        return 10_000
                    }()
                    let fields = try await HealthKitSnapshotReader().readFields(requestIfNeeded: false, stepGoal: goal)
                    fetchedBySourceId[src.id] = fields
                } catch HealthKitSnapshotReader.HealthError.databaseInaccessible {
                    healthLocked = true
                } catch {
                    // Keep cached state silently
                }
            case "weather":
                if let fields = await fetchWeatherFields(params: src.params) {
                    fetchedBySourceId[src.id] = fields
                }
            default:
                // Custom REST / RSS / MCP / Shortcut source matching src.kind
                guard let custom = resolveCustomSource(kindOrId: src.kind, in: catalog), custom.enabled else {
                    continue
                }
                customConfigBySourceId[src.id] = custom
                let token = KeychainStore.read(key: "source.secret.\(custom.id)")
                switch custom.kind {
                case .restAPI:
                    let resolvedParams = custom.queryParams.map { p -> RESTQueryParam in
                        guard p.isSecret else { return p }
                        let secret = KeychainStore.read(key: "source.qparam.\(custom.id).\(p.id)") ?? p.value
                        return RESTQueryParam(id: p.id, name: p.name, value: secret, isSecret: true)
                    }
                    if let (status, data) = try? await RESTTokenClient(session: session).fetchData(
                        urlString: custom.url,
                        authHeader: custom.authHeader,
                        token: token,
                        httpMethod: custom.httpMethod,
                        queryParams: resolvedParams,
                        requestBody: custom.requestBody
                    ),
                       (200..<300).contains(status) {
                        rawDataBySourceId[src.id] = (.restAPI, data)
                        fetchedBySourceId[src.id] = JSONPathExtractor.extractAllFields(jsonData: data)
                    }
                case .rss:
                    if let (status, data) = try? await RESTTokenClient(session: session).fetchData(urlString: custom.url, authHeader: custom.authHeader, token: token),
                       (200..<300).contains(status),
                       let feed = RSSFeedParser.parse(data: data) {
                        rawDataBySourceId[src.id] = (.rss, data)
                        fetchedBySourceId[src.id] = RSSFeedParser.asFields(feed)
                    }
                case .remoteMCP:
                    let client = StreamableMCPClient(session: session, timeout: isWidgetExtension ? 8 : 12)
                    let tools = custom.tools.isEmpty ? ((try? await client.listTools(serverURL: custom.url, token: token)) ?? []) : custom.tools
                    let explicitTool = src.params?.first(where: { $0.name == "tool" }).flatMap { param -> String? in
                        if case .string(let s) = param.value { return s }
                        return nil
                    }
                    let defaultTool = explicitTool ?? (tools.first(where: { !$0.isWrite }) ?? tools.first)?.name
                    let neededTools = Set(
                        spec.state
                            .filter { $0.from?.source == src.id }
                            .compactMap { decl -> String? in
                                guard let fieldName = decl.from?.field else { return defaultTool }
                                return custom.fields.first(where: { $0.enabled && $0.name == fieldName })?.tool ?? defaultTool
                            }
                    )
                    for toolName in neededTools {
                        let cacheKey = "\(src.id)::\(toolName)"
                        if let text = try? await client.callTool(serverURL: custom.url, token: token, toolName: toolName, readOnly: custom.readOnly),
                           let data = text.data(using: .utf8) {
                            mcpToolCache[cacheKey] = data
                            if toolName == defaultTool {
                                rawDataBySourceId[src.id] = (.remoteMCP, data)
                                fetchedBySourceId[src.id] = JSONPathExtractor.extractAllFields(jsonData: data)
                            }
                        }
                    }
                case .shortcut:
                    if let data = AppGroupStore.shared.loadShortcutPayload(sourceId: custom.id) {
                        rawDataBySourceId[src.id] = (.shortcut, data)
                        fetchedBySourceId[src.id] = JSONPathExtractor.extractAllFields(jsonData: data)
                    }
                }
            }
        }

        for decl in spec.state {
            guard let from = decl.from else { continue }
            var candidate: StateValue?

            // 1. Prefer user-confirmed CustomSourceFieldMapping (handles renamed keys, nested JSONPaths & per-tool MCP)
            if let custom = customConfigBySourceId[from.source],
               let mapping = custom.fields.first(where: { $0.enabled && $0.name == from.field }) {
                switch custom.kind {
                case .rss:
                    candidate = fetchedBySourceId[from.source]?[mapping.path] ?? fetchedBySourceId[from.source]?[from.field]
                case .remoteMCP:
                    let toolKey = mapping.tool.map { "\(from.source)::\($0)" }
                    let toolData = toolKey.flatMap { mcpToolCache[$0] } ?? rawDataBySourceId[from.source]?.data
                    if let toolData {
                        if mapping.path == "$" || mapping.path == "text" {
                            if let txt = String(data: toolData, encoding: .utf8) {
                                candidate = .text(txt)
                            }
                        } else {
                            candidate = JSONPathExtractor.extractField(mapping.path, jsonData: toolData)
                        }
                    }
                case .restAPI, .shortcut:
                    if let rawData = rawDataBySourceId[from.source]?.data {
                        candidate = JSONPathExtractor.extractField(mapping.path, jsonData: rawData)
                    }
                }
            }

            // 2. Built-in / direct field name lookup
            if candidate == nil {
                candidate = fetchedBySourceId[from.source]?[from.field]
            }

            // 3. Direct JSONPath fallback on raw REST / MCP / Shortcut payload
            if candidate == nil, let raw = rawDataBySourceId[from.source], raw.kind != .rss {
                candidate = JSONPathExtractor.extractField(from.field, jsonData: raw.data)
            }

            if let value = candidate, let coerced = coerce(value, to: decl.stateType) {
                if next.values[decl.key] != coerced {
                    next.values[decl.key] = coerced
                    anyUpdated = true
                }
            }
        }

        let mediaUpdated = await WidgetMediaCache.prefetchMedia(
            for: spec,
            state: next,
            session: session,
            isWidgetExtension: isWidgetExtension
        )

        if anyUpdated || mediaUpdated {
            next.lastError = nil
            next.updatedAt = Date()
        }
        return (next, healthLocked)
    }

    private func fetchWeatherFields(params: [WidgetSourceParam]?) async -> [String: StateValue]? {
        let d = AppGroupStore.defaults
        let paramPlace = params?.first(where: { $0.name == "place" }).flatMap { p -> String? in
            if case .string(let s) = p.value {
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                return (!t.isEmpty && t.lowercased() != "device") ? t : nil
            }
            return nil
        }
        let storedDefaultPlace = d.string(forKey: "weatherDefaultPlace")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasCoords = d.object(forKey: "weatherLat") != nil && d.object(forKey: "weatherLon") != nil
        let lat = d.double(forKey: "weatherLat")
        let lon = d.double(forKey: "weatherLon")

        let placeToUse = paramPlace ?? (storedDefaultPlace?.isEmpty == false ? storedDefaultPlace : (hasCoords ? nil : "Tokyo"))

        // 1. Prefer server-cached GET /v1/data/weather when session token is present
        if let token = KeychainStore.read(key: "hosted.session.token"), !token.isEmpty {
            let base = (d.string(forKey: "hosted.proxy.baseURL")?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "https://api.aiwidgetmaker.app"
            var comps = URLComponents(string: base.hasSuffix("/") ? String(base.dropLast()) + "/v1/data/weather" : base + "/v1/data/weather")
            if let placeToUse {
                comps?.queryItems = [URLQueryItem(name: "place", value: placeToUse)]
            } else if hasCoords {
                comps?.queryItems = [
                    URLQueryItem(name: "lat", value: String(OpenMeteoClient.rounded(lat))),
                    URLQueryItem(name: "lon", value: String(OpenMeteoClient.rounded(lon))),
                ]
            }
            if let url = comps?.url {
                var req = URLRequest(url: url, timeoutInterval: 8)
                req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
                req.setValue("application/json", forHTTPHeaderField: "Accept")
                if let (data, resp) = try? await session.data(for: req),
                   let http = resp as? HTTPURLResponse,
                   (200..<300).contains(http.statusCode),
                   let decoded = try? JSONDecoder().decode(ServerDataResponse.self, from: data),
                   decoded.ok,
                   !decoded.fields.isEmpty {
                    return decoded.fields
                }
            }
        }

        // 2. On-device Open-Meteo fallback when unauthenticated or proxy is unreachable
        let client = OpenMeteoClient(session: session)
        if let placeToUse, let forecast = try? await client.fetch(place: placeToUse) {
            return forecast.asFields()
        }
        if hasCoords, let forecast = try? await client.fetch(latitude: lat, longitude: lon) {
            return forecast.asFields()
        }
        return nil
    }

    private struct ServerDataResponse: Decodable {
        var ok: Bool
        var fields: [String: StateValue]
    }

    public static func hasMediaNodes(in spec: WidgetSpec) -> Bool {
        spec.layout.slots.allNodes.contains { hasMediaNodes($0.node) }
    }

    public static func hasMediaNodes(_ node: WidgetNode) -> Bool {
        switch node.kind {
        case .image, .mapSnapshot: return true
        default: return node.children.contains(where: hasMediaNodes)
        }
    }

    private func coerce(_ value: StateValue, to target: WidgetStateType) -> StateValue? {
        switch (target, value) {
        case (.number, .number),
             (.text, .text),
             (.flag, .flag),
             (.choice, .text),
             (.date, .text),
             (.date, .null),
             (.list, .list),
             (.series, .series),
             (.checklist, .checklist):
            return value
        case (.text, .number(let n)):
            return .text(WidgetRuntime.formatRuntimeNumber(n))
        case (.number, .text(let s)):
            if let d = Double(s.trimmingCharacters(in: .whitespaces)) { return .number(d) }
            return nil
        case (.checklist, .list(let items)):
            return .checklist(items.prefix(12).map { ChecklistEntry(label: String($0.prefix(40)), done: false) })
        default:
            return nil
        }
    }

    public static func capabilityId(for sourceId: String) -> String {
        let cleaned = sourceId.map { ($0.isLetter || $0.isNumber || $0 == "_") ? $0 : "_" }
        var str = String(cleaned)
        if str.isEmpty || !(str.first?.isLetter == true) {
            str = "src_" + str
        }
        return String(str.prefix(32))
    }

    private func resolveCustomSource(kindOrId: String, in catalog: [SharedDataSourceConfig]) -> SharedDataSourceConfig? {
        catalog.first { $0.id == kindOrId || Self.capabilityId(for: $0.id) == kindOrId }
    }
}
