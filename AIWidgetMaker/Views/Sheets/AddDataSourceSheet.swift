import SwiftUI
import SharedKit

// "Connect Any API" 3-tab Add Data Source sheet (REST API | RSS Feed | Remote MCP)
// with Bearer / Custom Header / URL Query Param Keychain auth and editable inferred fields.
struct AddDataSourceSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @State private var testing = false
    @State private var namingWithAI = false
    @State private var authMode: AuthMode = .bearer
    @State private var authParamName = "acl:consumerKey"
    @State private var customHeaderName = "X-API-Key"
    var initialKind: RemoteSourceKind

    private enum AuthMode: String, CaseIterable {
        case none = "None"
        case bearer = "Bearer"
        case header = "Header"
        case query = "Query Param"
    }

    private var urlFieldLabel: String {
        switch coordinator.addSourceForm.kind {
        case .restAPI: return "Endpoint URL (HTTPS)"
        case .rss: return "Feed URL (HTTPS)"
        case .remoteMCP: return "Server URL (HTTPS)"
        case .shortcut: return "Shortcut"
        }
    }

    private var testButtonLabel: String {
        switch coordinator.addSourceForm.kind {
        case .restAPI: return "⚡ Test & Infer Fields"
        case .rss: return "⚡ Test RSS Feed"
        case .remoteMCP: return "⚡ Test MCP & Discover Tools"
        case .shortcut: return "Test"
        }
    }

    private var canSave: Bool {
        !coordinator.addSourceForm.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isEditing: Bool { coordinator.addSourceForm.editingId != nil }

    private func syncAuthHeaderFromMode() {
        switch authMode {
        case .none:
            coordinator.addSourceForm.authHeader = ""
        case .bearer:
            coordinator.addSourceForm.authHeader = "Authorization: Bearer"
        case .header:
            let h = customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
            coordinator.addSourceForm.authHeader = h.isEmpty ? "X-API-Key" : h
        case .query:
            let p = authParamName.trimmingCharacters(in: .whitespacesAndNewlines)
            coordinator.addSourceForm.authHeader = p.isEmpty ? "" : "query:\(p)"
        }
    }

    private func loadAuthModeFromForm() {
        let h = coordinator.addSourceForm.authHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.isEmpty {
            authMode = .none
        } else if h.lowercased().hasPrefix("query:") {
            authMode = .query
            authParamName = String(h.dropFirst("query:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if h.lowercased() == "authorization: bearer" || h.lowercased() == "bearer" {
            authMode = .bearer
        } else {
            authMode = .header
            customHeaderName = h
        }
    }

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
                                set: { newKind in
                                    c.addSourceForm = .defaults(for: newKind)
                                    loadAuthModeFromForm()
                                }
                            )
                        )
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        field(label: "Label", text: $c.addSourceForm.label)
                        field(label: urlFieldLabel, text: $c.addSourceForm.url, mono: true)

                        if c.addSourceForm.kind != .rss {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Authentication").font(.system(size: 14)).foregroundStyle(.secondary)
                                Picker("Authentication", selection: $authMode) {
                                    ForEach(AuthMode.allCases, id: \.self) { mode in
                                        Text(mode.rawValue).tag(mode)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .onChange(of: authMode) { _, _ in syncAuthHeaderFromMode() }
                            }
                            if authMode == .header {
                                field(label: "Header Name (e.g. X-API-Key)", text: $customHeaderName, mono: true)
                                    .onChange(of: customHeaderName) { _, _ in syncAuthHeaderFromMode() }
                            } else if authMode == .query {
                                field(label: "Query Param (e.g. acl:consumerKey)", text: $authParamName, mono: true)
                                    .onChange(of: authParamName) { _, _ in syncAuthHeaderFromMode() }
                            }
                            if authMode != .none {
                                field(
                                    label: isEditing ? "Keychain Key/Token (leave blank to keep)" : "Keychain Key / Token",
                                    text: $c.addSourceForm.token,
                                    mono: true,
                                    secure: true
                                )
                            }
                        }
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
                        syncAuthHeaderFromMode()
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

                    if !c.addSourceForm.fields.isEmpty || c.addSourceForm.sampleResponse != nil {
                        inferredFieldsSection
                    }

                    if !c.addSourceForm.readOnly && !c.addSourceForm.writes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "Write Tools (Require Double-Tap Confirmation)")
                            ForEach(c.addSourceForm.writes, id: \.name) { w in
                                HStack {
                                    Text(w.name).font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    Spacer()
                                    PillBadge(text: "confirmWrite", tone: "amber")
                                }
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
                            }
                        }
                        .padding(14).groupedCard()
                    }

                    Text("Credentials stay locally in iOS Keychain — never sent to our servers.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .navigationTitle("\(isEditing ? "Edit" : "Add") \(coordinator.addSourceForm.kind.rawValue)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        syncAuthHeaderFromMode()
                        coordinator.saveAddSource()
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if coordinator.addSourceForm.editingId == nil {
                coordinator.addSourceForm = .defaults(for: initialKind)
            }
            loadAuthModeFromForm()
        }
    }

    private var inferredFieldsSection: some View {
        @Bindable var c = coordinator
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Fields for Widget AI (\(c.addSourceForm.fields.filter(\.enabled).count))")
                    .font(.system(size: 14, weight: .bold))
                Spacer()
                if c.addSourceForm.kind != .rss {
                    Button(namingWithAI ? "Naming…" : "✨ Auto-Name") {
                        namingWithAI = true
                        Task {
                            await coordinator.refineAddSourceFieldsWithAI(silent: false)
                            namingWithAI = false
                        }
                    }
                    .smallOutlineButton()
                    .disabled(namingWithAI)
                }
            }

            ForEach(c.addSourceForm.fields.indices, id: \.self) { idx in
                let fieldBinding = $c.addSourceForm.fields[idx]
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Toggle("", isOn: fieldBinding.enabled)
                            .labelsHidden()
                            .tint(Color(hex: 0x16A34A))
                        TextField("fieldName", text: fieldBinding.name)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                        PillBadge(text: fieldBinding.wrappedValue.type.rawValue, tone: "blue")
                    }
                    HStack(spacing: 6) {
                        Text(fieldBinding.wrappedValue.path)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        if let preview = fieldBinding.wrappedValue.samplePreview, !preview.isEmpty {
                            Text("· \(preview)")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.08)))
            }

            Button("+ Add Custom Field") {
                let nextIdx = c.addSourceForm.fields.count + 1
                c.addSourceForm.fields.append(
                    CustomSourceFieldMapping(
                        id: UUID().uuidString,
                        name: "field\(nextIdx)",
                        type: .text,
                        path: "$.value",
                        enabled: true
                    )
                )
            }
            .smallOutlineButton()
        }
        .padding(14).groupedCard()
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
