import Foundation

/// Unified deterministic data-source refresher shared by the main app (on Studio
/// create/edit, foreground sync, Ask refresh) and the WidgetKit extension (<8s per call,
/// reading App Group `sources-index.json` and shared Keychain tokens).
public struct WidgetDataRefresher: Sendable {
    public var session: URLSession
    public init(session: URLSession = .shared) { self.session = session }

    public func refresh(
        spec: WidgetSpec,
        snapshot: WidgetSnapshot,
        isWidgetExtension: Bool,
        sources: [SharedDataSourceConfig]? = nil
    ) async -> (snapshot: WidgetSnapshot, healthLocked: Bool) {
        var snap = snapshot
        snap.widgetId = spec.id
        var healthLocked = false
        var anyUpdated = false

        let catalog = sources ?? AppGroupStore.shared.loadSources()

        for binding in spec.dataSourceBindings {
            switch binding.sourceType {
            case .local:
                break

            case .eventKit:
                let ok = await EventKitSnapshotReader().refresh(into: &snap, requestIfNeeded: false)
                if ok { anyUpdated = true }

            case .healthKit:
                do {
                    let ok = try await HealthKitSnapshotReader().refresh(into: &snap, requestIfNeeded: false)
                    if ok { anyUpdated = true }
                } catch HealthKitSnapshotReader.HealthError.databaseInaccessible {
                    healthLocked = true
                } catch {
                    // Not authorized or unavailable — keep cached snapshot silently.
                }

            case .openMeteo:
                let d = AppGroupStore.defaults
                if d.object(forKey: "weatherLat") != nil && d.object(forKey: "weatherLon") != nil {
                    let lat = d.double(forKey: "weatherLat")
                    let lon = d.double(forKey: "weatherLon")
                    if let forecast = try? await OpenMeteoClient(session: session).fetch(latitude: lat, longitude: lon) {
                        forecast.apply(to: &snap)
                        anyUpdated = true
                    }
                }

            case .restToken:
                if let source = resolveSource(for: binding, preferredKinds: [.restAPI, .rss], in: catalog), source.enabled {
                    let token = KeychainStore.read(key: "source.secret.\(source.id)")
                    if let (status, data) = try? await RESTTokenClient(session: session).fetchData(urlString: source.url, authHeader: source.authHeader, token: token),
                       (200..<300).contains(status) {
                        if source.kind == .rss, let feed = RSSFeedParser.parse(data: data) {
                            RSSFeedParser.apply(feed, fieldMap: binding.fieldMap, to: &snap)
                            snap.lastError = nil
                            anyUpdated = true
                        } else if let fieldMap = binding.fieldMap, JSONPathExtractor.apply(fieldMap: fieldMap, jsonData: data, to: &snap) {
                            snap.lastError = nil
                            anyUpdated = true
                        } else if let compacted = JSONSampleCompactor.compactAndDescribe(data: data) {
                            // Best-effort headline fallback if no fieldMap was provided.
                            if snap.strings["headline"] == nil {
                                snap.strings["headline"] = String(compacted.sample.prefix(64))
                            }
                            anyUpdated = true
                        }
                    }
                }

            case .remoteMCP:
                if let source = resolveSource(for: binding, preferredKinds: [.remoteMCP], in: catalog), source.enabled {
                    let token = KeychainStore.read(key: "source.secret.\(source.id)")
                    let client = StreamableMCPClient(session: session, timeout: isWidgetExtension ? 8 : 12)
                    let readOnly = binding.readOnly || source.readOnly
                    let toolName: String?
                    if let explicit = binding.mcpToolName, !explicit.isEmpty {
                        toolName = explicit
                    } else {
                        let tools = source.tools.isEmpty ? ((try? await client.listTools(serverURL: source.url, token: token)) ?? []) : source.tools
                        toolName = (tools.first(where: { !$0.isWrite }) ?? tools.first)?.name
                    }
                    if let toolName,
                       let text = try? await client.callTool(
                           serverURL: source.url,
                           token: token,
                           toolName: toolName,
                           argumentsJSON: binding.mcpArgumentsJSON ?? "{}",
                           readOnly: readOnly
                       ),
                       let data = text.data(using: .utf8) {
                        if let fieldMap = binding.fieldMap, JSONPathExtractor.apply(fieldMap: fieldMap, jsonData: data, to: &snap) {
                            snap.lastError = nil
                            anyUpdated = true
                        } else {
                            snap.strings["footerMeta"] = "\(source.name) · updated"
                            snap.stringArrays["bullets"] = Array((snap.stringArrays["bullets"] ?? []).prefix(2)) + [String(text.prefix(120))]
                            anyUpdated = true
                        }
                    }
                }
            }
        }

        let mediaUpdated = await WidgetMediaCache.prefetchMedia(
            for: spec,
            snapshot: snap,
            session: session,
            isWidgetExtension: isWidgetExtension
        )

        if anyUpdated || mediaUpdated {
            SnapshotMutator.refreshDerivedLabels(&snap)
            snap.updatedAt = Date()
        }
        return (snap, healthLocked)
    }

    public static func hasMediaNodes(in spec: WidgetSpec) -> Bool {
        hasMediaNodes(spec.rootNode, components: spec.components, visited: [])
    }

    public static func hasMediaNodes(_ node: WidgetNode) -> Bool {
        hasMediaNodes(node, components: [:], visited: [])
    }

    private static func hasMediaNodes(
        _ node: WidgetNode,
        components: [String: WidgetNode],
        visited: Set<String>
    ) -> Bool {
        switch node {
        case .image, .mapSnapshot:
            return true
        case .component(let name):
            guard !visited.contains(name), let component = components[name] else { return false }
            return hasMediaNodes(component, components: components, visited: visited.union([name]))
        default:
            return node.children.contains { hasMediaNodes($0, components: components, visited: visited) }
        }
    }

    private func resolveSource(
        for binding: WidgetDataBinding,
        preferredKinds: [RemoteSourceKind],
        in catalog: [SharedDataSourceConfig]
    ) -> SharedDataSourceConfig? {
        if let sourceId = binding.sourceId, let exact = catalog.first(where: { $0.id == sourceId }) {
            return exact
        }
        return catalog.first(where: { $0.enabled && preferredKinds.contains($0.kind) })
    }
}
