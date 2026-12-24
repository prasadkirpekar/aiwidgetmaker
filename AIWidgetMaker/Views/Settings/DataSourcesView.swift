import SwiftUI
import SharedKit

// LLD §9.2G.2 — Data Sources & Remote MCP: native, PATs (Keychain), MCP inspector.
struct DataSourcesView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @State private var expanded: Set<String> = []
    @State private var testingId: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SectionLabel(text: "On-Device Native Sources (Private · Zero Server)")
                VStack(spacing: 0) {
                    ForEach(Array(coordinator.nativeSources.enumerated()), id: \.element.id) { idx, src in
                        HStack(spacing: 12) {
                            Image(systemName: src.id == "ns-health" ? "heart.fill" : (src.id == "ns-loc" ? "location.fill" : (src.id == "ns-weather" ? "cloud.sun.fill" : "calendar")))
                                .frame(width: 34, height: 34)
                                .background(RoundedRectangle(cornerRadius: 9).fill(src.enabled ? Color(hex: 0x16A34A).opacity(0.14) : Color.secondary.opacity(0.12)))
                                .foregroundStyle(src.enabled ? Color(hex: 0x16A34A) : Color.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(src.name).font(.system(size: 16, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                                Text(src.tech).font(.system(size: 13)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(get: { src.enabled }, set: { v in
                                Task { await coordinator.setNativeSourceEnabled(id: src.id, enabled: v) }
                            })).labelsHidden().tint(Color(hex: 0x16A34A))
                            .accessibilityLabel(src.name)
                        }
                        .padding(.horizontal, 14).frame(minHeight: 56)
                        if src.id == "ns-weather" && FeatureFlags.serverWeather && src.enabled {
                            HStack(spacing: 10) {
                                Text("Default City")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                TextField("Tokyo", text: Binding(
                                    get: { coordinator.weatherDefaultPlace },
                                    set: { coordinator.weatherDefaultPlace = $0 }
                                ))
                                .font(.system(size: 14))
                                .multilineTextAlignment(.trailing)
                                .autocorrectionDisabled()
                            }
                            .padding(.horizontal, 14).padding(.bottom, 10)
                        }
                        if idx < coordinator.nativeSources.count - 1 { Divider().padding(.leading, 58) }
                    }
                }.groupedCard()

                if FeatureFlags.remoteDataSourcesAndMCP {
                    sourceSection(
                        kind: .restAPI,
                        title: "REST APIs",
                        emptyText: "No REST APIs added yet",
                        addTitle: "Add REST API",
                        addSubtitle: "Connect an HTTPS JSON API endpoint",
                        icon: "curlybraces",
                        tint: Color(hex: 0x2563EB)
                    )

                    sourceSection(
                        kind: .rss,
                        title: "RSS Feeds",
                        emptyText: "No RSS feeds added yet",
                        addTitle: "Add RSS Feed",
                        addSubtitle: "Follow an RSS or Atom XML feed",
                        icon: "dot.radiowaves.up.forward",
                        tint: Color(hex: 0xEA580C)
                    )

                    sourceSection(
                        kind: .remoteMCP,
                        title: "Remote MCP Servers",
                        emptyText: "No MCP servers added yet",
                        addTitle: "Add Remote MCP Server",
                        addSubtitle: "Connect a Streamable HTTP MCP server",
                        icon: "server.rack",
                        tint: Color(hex: 0x7C3AED)
                    )

                    shortcutSourcesSection
                }

                Text(FeatureFlags.remoteDataSourcesAndMCP
                     ? "Credentials stay securely encrypted on-device in iOS Keychain."
                     : "On-device data stays private on your iPhone.")
                    .font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.horizontal, 8)
            }
            .padding(16)
            .readableContentWidth(680)
        }
        .navigationTitle("Data Sources")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if FeatureFlags.remoteDataSourcesAndMCP {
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

    private func sourceSection(
        kind: RemoteSourceKind,
        title: String,
        emptyText: String,
        addTitle: String,
        addSubtitle: String,
        icon: String,
        tint: Color
    ) -> some View {
        let items = coordinator.remoteEndpoints.filter { $0.kind == kind }
        return VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: title)
            VStack(spacing: 0) {
                if items.isEmpty {
                    Text(emptyText)
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14).padding(.vertical, 12)
                } else {
                    ForEach(Array(items.enumerated()), id: \.element.id) { idx, ep in
                        endpointRow(ep, icon: icon, tint: tint)
                        if idx < items.count - 1 { Divider().padding(.leading, 58) }
                    }
                }
                Divider()
                Button { coordinator.openAddSource(kind) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus").frame(width: 34, height: 34)
                            .background(RoundedRectangle(cornerRadius: 9).fill(tint.opacity(0.14)))
                            .foregroundStyle(tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(addTitle).font(.system(size: 16, weight: .semibold)).foregroundStyle(tint)
                            Text(addSubtitle)
                                .font(.system(size: 13)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 14)).foregroundStyle(.secondary)
                    }.padding(.horizontal, 14).frame(minHeight: 56)
                }.buttonStyle(PressableRowStyle())
            }.groupedCard()
        }
    }

    private func endpointRow(_ ep: RemoteEndpoint, icon: String, tint: Color) -> some View {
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
                Button { if expanded.contains(ep.id) { expanded.remove(ep.id) } else { expanded.insert(ep.id) } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: icon).frame(width: 34, height: 34)
                            .background(RoundedRectangle(cornerRadius: 9).fill(ep.enabled ? tint.opacity(0.14) : Color.secondary.opacity(0.12)))
                            .foregroundStyle(ep.enabled ? tint : Color.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                            Text(subtitle).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.85)
                        }
                        Spacer()
                    }
                }.buttonStyle(PressableRowStyle())
                Spacer()
                Toggle("", isOn: Binding(get: { ep.enabled }, set: { v in
                    coordinator.toggleRemoteEndpoint(id: ep.id, enabled: v)
                })).labelsHidden().tint(Color(hex: 0x16A34A))
                .accessibilityLabel(ep.name.isEmpty ? ep.kind.rawValue : ep.name)
            }
            .padding(.horizontal, 14).frame(minHeight: 56)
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
                        } else {
                            PillBadge(text: ep.readOnly ? "Read-Only Enforced" : "Read-Write", tone: ep.readOnly ? "green" : "amber")
                        }
                    }
                    let authLabel = ep.authHeader.isEmpty ? "No auth header" : ep.authHeader
                    Text("\(authLabel) · \(ep.tokenMask)").font(.system(size: 13)).foregroundStyle(.secondary)
                    if ep.kind == .remoteMCP && !ep.tools.isEmpty {
                        Text("Discovered MCP Tools (\(ep.tools.count))").font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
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
                        if ep.kind != .rss {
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
                .padding(14)
                .background(Color.secondary.opacity(0.06))
            }
        }
    }
    private var shortcutSourcesSection: some View {
        let items = coordinator.remoteEndpoints.filter { $0.kind == .shortcut }
        return Group {
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Apple Shortcuts Outputs")
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { idx, ep in
                            endpointRow(ep, icon: "square.stack.3d.up.fill", tint: Color(hex: 0x16A34A))
                            if idx < items.count - 1 { Divider().padding(.leading, 58) }
                        }
                    }.groupedCard()
                }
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

// MARK: - Canvas Previews
#Preview("Data Sources") {
    NavigationStack {
        DataSourcesView()
    }
    .environment(PreviewSupport.make())
}

