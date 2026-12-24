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
                let d = AppGroupStore.defaults
                if d.object(forKey: "weatherLat") != nil && d.object(forKey: "weatherLon") != nil {
                    let lat = d.double(forKey: "weatherLat")
                    let lon = d.double(forKey: "weatherLon")
                    if let forecast = try? await OpenMeteoClient(session: session).fetch(latitude: lat, longitude: lon) {
                        fetchedBySourceId[src.id] = forecast.asFields()
                    }
                }
            default:
                // Custom REST / RSS / MCP source matching src.kind (normalized ID or exact ID)
                guard let custom = resolveCustomSource(kindOrId: src.kind, in: catalog), custom.enabled else {
                    continue
                }
                let token = KeychainStore.read(key: "source.secret.\(custom.id)")
                switch custom.kind {
                case .restAPI:
                    if let (status, data) = try? await RESTTokenClient(session: session).fetchData(urlString: custom.url, authHeader: custom.authHeader, token: token),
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
                    let toolName = explicitTool ?? (tools.first(where: { !$0.isWrite }) ?? tools.first)?.name
                    if let toolName,
                       let text = try? await client.callTool(serverURL: custom.url, token: token, toolName: toolName, readOnly: custom.readOnly),
                       let data = text.data(using: .utf8) {
                        rawDataBySourceId[src.id] = (.remoteMCP, data)
                        fetchedBySourceId[src.id] = JSONPathExtractor.extractAllFields(jsonData: data)
                    }
                }
            }
        }

        for decl in spec.state {
            guard let from = decl.from else { continue }
            var candidate = fetchedBySourceId[from.source]?[from.field]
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
