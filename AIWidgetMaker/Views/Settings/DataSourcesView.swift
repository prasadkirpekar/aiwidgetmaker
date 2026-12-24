import SwiftUI
import SharedKit

// Data Sources & Remote MCP — matches SettingsRootView & AIProviderSettingsView design language.
struct DataSourcesView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @State private var expanded: Set<String> = []
    @State private var testingId: String?

    private var cardStrokeColor: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                builtInSection

                if FeatureFlags.remoteDataSourcesAndMCP && coordinator.remoteConfig.customSourcesEnabled {
                    if !coordinator.remoteEndpoints.isEmpty {
                        connectedSourcesSection
                    }
                    addCustomSourceSection
                } else {
                    Text("On-device data stays private on your iPhone.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .readableContentWidth(680)
        }
        .navigationTitle("Data Sources")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if FeatureFlags.remoteDataSourcesAndMCP && coordinator.remoteConfig.customSourcesEnabled {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Add") {
                        Button("REST API", systemImage: "curlybraces") {
                            coordinator.openAddSource(.restAPI)
                        }
                        Button("RSS Feed", systemImage: "dot.radiowaves.up.forward") {
                            coordinator.openAddSource(.rss)
                        }
                        Button("Remote MCP Server", systemImage: "server.rack") {
                            coordinator.openAddSource(.remoteMCP)
                        }
                    }
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .onAppear { coordinator.refreshNativePermissionStates() }
    }

    private var builtInSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Built-In")
            VStack(spacing: 0) {
                ForEach(Array(coordinator.nativeSources.enumerated()), id: \.element.id) { idx, src in
                    HStack(spacing: 12) {
                        Image(systemName: iconName(for: src.id))
                            .font(.system(size: 17))
                            .foregroundStyle(Color.primary)
                            .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(src.name)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(src.tech)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Toggle("", isOn: Binding(get: { src.enabled }, set: { v in
                            Task { await coordinator.setNativeSourceEnabled(id: src.id, enabled: v) }
                        }))
                        .labelsHidden()
                        .tint(Color(hex: 0x16A34A))
                        .accessibilityLabel(src.name)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)

                    if src.id == "ns-weather" && FeatureFlags.serverWeather && src.enabled {
                        Divider().padding(.leading, 48)
                        HStack(spacing: 12) {
                            Text("Default City")
                                .font(.system(size: 15))
                                .foregroundStyle(Color.primary)
                                .padding(.leading, 34)
                            Spacer(minLength: 8)
                            TextField("Tokyo", text: Binding(
                                get: { coordinator.weatherDefaultPlace },
                                set: { coordinator.weatherDefaultPlace = $0 }
                            ))
                            .font(.system(size: 15))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                    }

                    if idx < coordinator.nativeSources.count - 1 {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            .dataSourceCard(stroke: cardStrokeColor)
        }
    }

    private var connectedSourcesSection: some View {
        let items = coordinator.remoteEndpoints
        return VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Connected Sources")
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, ep in
                    endpointRow(ep)
                    if idx < items.count - 1 {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            .dataSourceCard(stroke: cardStrokeColor)
        }
    }

    private var addCustomSourceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Add Custom Source")
            VStack(spacing: 0) {
                addSourceRow(
                    icon: "curlybraces",
                    title: "REST API",
                    subtitle: "Connect any HTTPS JSON endpoint"
                ) {
                    coordinator.openAddSource(.restAPI)
                }
                Divider().padding(.leading, 48)
                addSourceRow(
                    icon: "dot.radiowaves.up.forward",
                    title: "RSS Feed",
                    subtitle: "Follow an RSS or Atom news feed"
                ) {
                    coordinator.openAddSource(.rss)
                }
                Divider().padding(.leading, 48)
                addSourceRow(
                    icon: "server.rack",
                    title: "Remote MCP Server",
                    subtitle: "Connect read-only Streamable HTTP tools"
                ) {
                    coordinator.openAddSource(.remoteMCP)
                }
            }
            .dataSourceCard(stroke: cardStrokeColor)

            Text("API keys and access tokens stay encrypted on this device in iOS Keychain. You can also push data from Apple Shortcuts.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func addSourceRow(
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17))
                    .foregroundStyle(Color.primary)
                    .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
    }

    private func iconName(for nativeSourceId: String) -> String {
        switch nativeSourceId {
        case "ns-health": return "heart"
        case "ns-loc": return "location"
        case "ns-weather": return "cloud.sun"
        default: return "calendar"
        }
    }

    private func iconName(for kind: RemoteSourceKind) -> String {
        switch kind {
        case .restAPI: return "curlybraces"
        case .rss: return "dot.radiowaves.up.forward"
        case .remoteMCP: return "server.rack"
        case .shortcut: return "square.stack.3d.up"
        }
    }

    private func endpointRow(_ ep: RemoteEndpoint) -> some View {
        let isExpanded = expanded.contains(ep.id)
        let title = ep.name.isEmpty ? ep.url : ep.name
        let subtitle = ep.kind == .remoteMCP
            ? "\(ep.tools.count) tools · Tap to inspect"
            : ep.url
        let kindTone: String = switch ep.kind {
        case .restAPI: "blue"
        case .rss: "amber"
        case .remoteMCP: "purple"
        case .shortcut: "green"
        }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Button {
                    if expanded.contains(ep.id) { expanded.remove(ep.id) } else { expanded.insert(ep.id) }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: iconName(for: ep.kind))
                            .font(.system(size: 17))
                            .foregroundStyle(ep.enabled ? Color.primary : Color.secondary)
                            .frame(width: 22, height: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text(subtitle)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Toggle("", isOn: Binding(get: { ep.enabled }, set: { v in
                    coordinator.toggleRemoteEndpoint(id: ep.id, enabled: v)
                }))
                .labelsHidden()
                .tint(Color(hex: 0x16A34A))
                .accessibilityLabel(ep.name.isEmpty ? ep.kind.rawValue : ep.name)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    Text(ep.url)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        PillBadge(text: ep.kind.rawValue, tone: kindTone)
                        if ep.kind == .rss {
                            PillBadge(text: "Read-Only Feed", tone: "green")
                        } else if ep.kind == .restAPI {
                            PillBadge(text: ep.httpMethod, tone: ep.httpMethod == "GET" ? "green" : "amber")
                            if !ep.queryParams.isEmpty {
                                PillBadge(text: "\(ep.queryParams.count) \(ep.queryParams.count == 1 ? "param" : "params")", tone: "blue")
                            }
                        } else {
                            PillBadge(text: ep.readOnly ? "Read-Only Enforced" : "Read-Write", tone: ep.readOnly ? "green" : "amber")
                        }
                    }
                    let authLabel = ep.authHeader.isEmpty ? "No auth header" : ep.authHeader
                    Text("\(authLabel) · \(ep.tokenMask)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    if ep.kind == .remoteMCP && !ep.tools.isEmpty {
                        Text("Discovered MCP Tools (\(ep.tools.count))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        FlexiblePills(items: ep.tools)
                    }
                    if let status = ep.testStatus {
                        let ok = status.hasPrefix("Connected") || status.contains("HTTP 2")
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            Text(status).font(.system(size: 13))
                            Spacer()
                        }
                        .foregroundStyle(ok ? Color(hex: 0x16A34A) : Color(hex: 0xD97706))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12).fill((ok ? Color(hex: 0x16A34A) : Color(hex: 0xD97706)).opacity(0.12)))
                    }
                    if !ep.fields.isEmpty {
                        Text("Confirmed Fields for AI (\(ep.fields.filter(\.enabled).count))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        FlexiblePills(items: ep.fields.filter(\.enabled).prefix(10).map { "\($0.name): \($0.type.rawValue)" })
                    } else if !ep.sampleSchema.isEmpty {
                        Text("Detected Schema for AI")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        FlexiblePills(items: Array(ep.sampleSchema.prefix(8)))
                    } else if let sample = ep.sampleResponse, !sample.isEmpty {
                        Text("Cached Sample Preview")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(sample)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(4)
                    }
                    HStack(spacing: 8) {
                        Button(testingId == ep.id ? "Testing…" : "Test") {
                            testingId = ep.id
                            Task { await coordinator.testRemoteEndpoint(id: ep.id); testingId = nil }
                        }.smallOutlineButton().disabled(testingId == ep.id)
                        Button("Edit") {
                            coordinator.openEditSource(id: ep.id)
                        }.smallOutlineButton()
                        if ep.sampleResponse != nil || !ep.sampleSchema.isEmpty {
                            Button("Clear Sample") {
                                coordinator.clearEndpointSample(id: ep.id)
                            }.smallOutlineButton()
                        }
                        if ep.kind == .remoteMCP {
                            Button(ep.readOnly ? "Read-Only: ON" : "Read-Only: OFF") {
                                coordinator.toggleRemoteEndpointReadOnly(id: ep.id)
                            }.smallOutlineButton()
                        }
                        Button("Remove", role: .destructive) {
                            expanded.remove(ep.id)
                            coordinator.removeRemoteEndpoint(id: ep.id)
                        }.smallOutlineButton()
                        Spacer()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.primary.opacity(colorScheme == .dark ? 0.04 : 0.03))
            }
        }
    }
}

struct FlexiblePills: View {
    var items: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6, alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(items, id: \.self) { t in
                Text(t).font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.14)))
            }
        }
    }
}

private extension View {
    func dataSourceCard(stroke: Color) -> some View {
        background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(stroke, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Canvas Previews
#Preview("Data Sources") {
    NavigationStack {
        DataSourcesView()
    }
    .environment(PreviewSupport.make())
}
