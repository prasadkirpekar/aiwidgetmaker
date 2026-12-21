import SwiftUI
import SharedKit

// LLD §9.2H.7 — 3-tab Add Data Source (REST API | RSS Feed | Remote MCP).
struct AddDataSourceSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @State private var testing = false
    var initialKind: RemoteSourceKind

    private var urlFieldLabel: String {
        switch coordinator.addSourceForm.kind {
        case .restAPI: return "Endpoint URL"
        case .rss: return "Feed URL"
        case .remoteMCP: return "Server URL"
        }
    }

    private var testButtonLabel: String {
        switch coordinator.addSourceForm.kind {
        case .restAPI: return "⚡ Test REST Endpoint"
        case .rss: return "⚡ Test RSS Feed"
        case .remoteMCP: return "⚡ Test MCP Server"
        }
    }

    private var canSave: Bool {
        !coordinator.addSourceForm.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isEditing: Bool { coordinator.addSourceForm.editingId != nil }

    var body: some View {
        @Bindable var c = coordinator
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if !isEditing {
                        SegmentedControl(
                            options: [(.restAPI, "REST API"), (.rss, "RSS"), (.remoteMCP, "MCP")],
                            selection: Binding(
                                get: { c.addSourceForm.kind },
                                set: { newKind in c.addSourceForm = .defaults(for: newKind) }
                            )
                        )
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        field(label: "Label", text: $c.addSourceForm.label)
                        field(label: urlFieldLabel, text: $c.addSourceForm.url, mono: true)
                        field(
                            label: c.addSourceForm.kind == .remoteMCP ? "Auth Header" : "Auth Header (Optional)",
                            text: $c.addSourceForm.authHeader,
                            mono: true
                        )
                        field(
                            label: isEditing
                                ? "Keychain Token (leave blank to keep saved)"
                                : (c.addSourceForm.kind == .remoteMCP ? "Keychain Token" : "Keychain Token (Optional)"),
                            text: $c.addSourceForm.token,
                            mono: true,
                            secure: true
                        )
                    }
                    .padding(14).groupedCard()

                    if c.addSourceForm.kind == .rss {
                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield").foregroundStyle(Color(hex: 0x16A34A))
                            Text("RSS feeds are strictly read-only GET requests.")
                                .font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).groupedCard()
                    } else {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Read-Only (Recommended)").font(.system(size: 16, weight: .medium))
                                Text(c.addSourceForm.kind == .remoteMCP ? "Blocks mutating MCP tools from widgets" : "Blocks POST/PUT/DELETE from widgets")
                                    .font(.system(size: 13)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: $c.addSourceForm.readOnly).labelsHidden().tint(Color(hex: 0x16A34A))
                        }
                        .padding(14).groupedCard()
                    }

                    Button(testing ? "Testing…" : testButtonLabel) {
                        testing = true
                        Task { await coordinator.testAddSourceForm(); testing = false }
                    }.secondaryButtonStyle().disabled(testing || !canSave)

                    if let result = coordinator.addSourceForm.testResult {
                        let ok = result.hasPrefix("Connected") || result.contains("HTTP 2")
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            Text(result).font(.system(size: 13))
                            Spacer()
                        }
                        .foregroundStyle(ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12).fill((ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626)).opacity(0.12)))
                    }
                    Text("Credentials are saved locally in iOS Keychain.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .navigationTitle("\(isEditing ? "Edit" : "Add") \(coordinator.addSourceForm.kind.rawValue)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { coordinator.saveAddSource(); dismiss() }
                        .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if coordinator.addSourceForm.editingId == nil {
                coordinator.addSourceForm = .defaults(for: initialKind)
            }
        }
    }

    private func field(label: String, text: Binding<String>, mono: Bool = false, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 14)).foregroundStyle(.secondary)
            Group {
                if secure { SecureField("", text: text) } else { TextField("", text: text) }
            }
            .font(.system(size: mono ? 13 : 15, design: mono ? .monospaced : .default))
            .autocapitalization(.none)
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.10)))
        }
    }
}

// MARK: - Canvas Previews
#Preview("Add Data Source — REST") {
    AddDataSourceSheet(initialKind: .restAPI)
        .environment(PreviewSupport.make())
}
#Preview("Add Data Source — RSS") {
    AddDataSourceSheet(initialKind: .rss)
        .environment(PreviewSupport.make())
}
#Preview("Add Data Source — MCP") {
    AddDataSourceSheet(initialKind: .remoteMCP)
        .environment(PreviewSupport.make())
}

