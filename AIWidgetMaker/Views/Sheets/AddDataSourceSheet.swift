import SwiftUI
import SharedKit

// Routes to a dedicated, Settings-styled sheet for each custom data source type (no internal tab switcher).
struct AddDataSourceSheet: View {
    var initialKind: RemoteSourceKind

    var body: some View {
        switch initialKind {
        case .restAPI:
            AddRESTSourceSheet()
        case .rss:
            AddRSSSourceSheet()
        case .remoteMCP, .shortcut:
            AddMCPSourceSheet()
        }
    }
}

// MARK: - REST API Sheet (GET / POST / PUT / PATCH / DELETE + Multi-Query Params)

private struct AddRESTSourceSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var testing = false
    @State private var authMode: RESTAuthMode = .none
    @State private var customHeaderName = "X-API-Key"

    private let httpMethods = ["GET", "POST", "PUT", "PATCH", "DELETE"]

    private enum RESTAuthMode: String, CaseIterable {
        case none = "None"
        case bearer = "Bearer"
        case header = "Header"
    }

    private var isEditing: Bool { coordinator.addSourceForm.editingId != nil }
    private var canSave: Bool {
        !coordinator.addSourceForm.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var cardStroke: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    private var queryPreviewString: String {
        let parts = coordinator.addSourceForm.queryParams.compactMap { p -> String? in
            let name = p.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            let val = p.isSecret ? "••••" : p.value
            return "\(name)=\(val)"
        }
        return parts.isEmpty ? "" : "?" + parts.joined(separator: "&")
    }

    private func syncAuthHeader() {
        switch authMode {
        case .none:
            coordinator.addSourceForm.authHeader = ""
        case .bearer:
            coordinator.addSourceForm.authHeader = "Authorization: Bearer"
        case .header:
            let h = customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
            coordinator.addSourceForm.authHeader = h.isEmpty ? "X-API-Key" : h
        }
    }

    private func loadAuthModeAndMigrateLegacyQuery() {
        let h = coordinator.addSourceForm.authHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.isEmpty {
            authMode = .none
        } else if h.lowercased().hasPrefix("query:") {
            let p = String(h.dropFirst("query:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !p.isEmpty && !coordinator.addSourceForm.queryParams.contains(where: { $0.name == p }) {
                let legacyToken = coordinator.addSourceForm.editingId.flatMap { KeychainStore.read(key: "source.secret.\($0)") } ?? ""
                coordinator.addSourceForm.queryParams.append(
                    RESTQueryParam(name: p, value: legacyToken, isSecret: true)
                )
            }
            coordinator.addSourceForm.authHeader = ""
            authMode = .none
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
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Endpoint")
                        VStack(alignment: .leading, spacing: 12) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("HTTP Method")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                Picker("HTTP Method", selection: $c.addSourceForm.httpMethod) {
                                    ForEach(httpMethods, id: \.self) { m in
                                        Text(m).tag(m)
                                    }
                                }
                                .pickerStyle(.segmented)
                            }
                            SourceTextField(label: "Label", placeholder: "e.g. Transit Status", text: $c.addSourceForm.label)
                            SourceTextField(label: "Endpoint URL (HTTPS)", placeholder: "https://api.example.com/data", text: $c.addSourceForm.url, mono: true)
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Query Parameters")
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach($c.addSourceForm.queryParams) { $param in
                                HStack(spacing: 8) {
                                    TextField("key", text: $param.name)
                                        .font(.system(size: 13, design: .monospaced))
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                        .padding(.horizontal, 10)
                                        .frame(maxWidth: .infinity, minHeight: 40)
                                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.06)))

                                    Group {
                                        if param.isSecret {
                                            SecureField("secret", text: $param.value)
                                        } else {
                                            TextField("value", text: $param.value)
                                        }
                                    }
                                    .font(.system(size: 13, design: .monospaced))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding(.horizontal, 10)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.06)))

                                    Button {
                                        param.isSecret.toggle()
                                    } label: {
                                        Image(systemName: param.isSecret ? "lock.fill" : "lock.open")
                                            .font(.system(size: 14, weight: .medium))
                                            .foregroundStyle(param.isSecret ? Color(hex: 0x16A34A) : Color.secondary)
                                            .frame(width: 32, height: 36)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(param.isSecret ? "Secret parameter (stored in Keychain)" : "Mark parameter as secret")

                                    Button {
                                        let id = param.id
                                        c.addSourceForm.queryParams.removeAll { $0.id == id }
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .font(.system(size: 17))
                                            .foregroundStyle(Color.secondary)
                                            .frame(width: 28, height: 36)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Remove parameter")
                                }
                            }

                            Button {
                                c.addSourceForm.queryParams.append(RESTQueryParam())
                            } label: {
                                Label("Add Query Parameter", systemImage: "plus")
                                    .font(.system(size: 14, weight: .medium))
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color(hex: 0x2563EB))
                            .frame(minHeight: 34)

                            if !queryPreviewString.isEmpty {
                                Text("Query string: \(queryPreviewString)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    if c.addSourceForm.httpMethod != "GET" {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "Request Body")
                            VStack(alignment: .leading, spacing: 8) {
                                TextEditor(text: $c.addSourceForm.requestBody)
                                    .font(.system(size: 13, design: .monospaced))
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .scrollContentBackground(.hidden)
                                    .padding(8)
                                    .frame(minHeight: 96)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.06)))
                                Text("Sent as application/json")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(16)
                            .sourceFormCard(stroke: cardStroke)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Authentication")
                        VStack(alignment: .leading, spacing: 12) {
                            Picker("Authentication", selection: $authMode) {
                                ForEach(RESTAuthMode.allCases, id: \.self) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: authMode) { _, _ in syncAuthHeader() }

                            switch authMode {
                            case .none:
                                Text("No header authentication required.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            case .bearer:
                                SourceTextField(
                                    label: isEditing ? "Bearer Token (leave blank to keep)" : "Bearer Token",
                                    placeholder: "Paste token…",
                                    text: $c.addSourceForm.token,
                                    mono: true,
                                    secure: true
                                )
                                Text("Sent in the Authorization: Bearer header.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            case .header:
                                SourceTextField(
                                    label: "Header Name",
                                    placeholder: "X-API-Key",
                                    text: $customHeaderName,
                                    mono: true
                                )
                                .onChange(of: customHeaderName) { _, _ in syncAuthHeader() }
                                SourceTextField(
                                    label: isEditing ? "API Key (leave blank to keep)" : "API Key",
                                    placeholder: "Paste key…",
                                    text: $c.addSourceForm.token,
                                    mono: true,
                                    secure: true
                                )
                            }
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    Button {
                        testing = true
                        syncAuthHeader()
                        Task { await coordinator.testAddSourceForm(); testing = false }
                    } label: {
                        if testing {
                            Label("Testing…", systemImage: "bolt")
                        } else {
                            Label("Test & Infer Fields", systemImage: "bolt")
                        }
                    }
                    .secondaryButtonStyle()
                    .disabled(testing || !canSave)

                    if let result = coordinator.addSourceForm.testResult {
                        SourceTestResultBanner(text: result)
                    }

                    if !c.addSourceForm.fields.isEmpty || c.addSourceForm.sampleResponse != nil {
                        SourceInferredFieldsCard(allowAutoName: true)
                    }

                    Text("Tokens and locked query parameters stay encrypted on this device in iOS Keychain.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .readableContentWidth(640)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit REST API" : "Add REST API")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        syncAuthHeader()
                        coordinator.saveAddSource()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if coordinator.addSourceForm.editingId == nil {
                coordinator.addSourceForm = .defaults(for: .restAPI)
            }
            loadAuthModeAndMigrateLegacyQuery()
        }
    }
}

// MARK: - RSS Feed Sheet (Strictly Read-Only)

private struct AddRSSSourceSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var testing = false

    private var isEditing: Bool { coordinator.addSourceForm.editingId != nil }
    private var canSave: Bool {
        !coordinator.addSourceForm.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var cardStroke: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    var body: some View {
        @Bindable var c = coordinator
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Feed")
                        VStack(spacing: 12) {
                            SourceTextField(label: "Label", placeholder: "e.g. Tech News", text: $c.addSourceForm.label)
                            SourceTextField(label: "Feed URL (HTTPS)", placeholder: "https://example.com/feed.xml", text: $c.addSourceForm.url, mono: true)
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    Button {
                        testing = true
                        c.addSourceForm.readOnly = true
                        Task { await coordinator.testAddSourceForm(); testing = false }
                    } label: {
                        if testing {
                            Label("Testing…", systemImage: "dot.radiowaves.up.forward")
                        } else {
                            Label("Test RSS Feed", systemImage: "dot.radiowaves.up.forward")
                        }
                    }
                    .secondaryButtonStyle()
                    .disabled(testing || !canSave)

                    if let result = coordinator.addSourceForm.testResult {
                        SourceTestResultBanner(text: result)
                    }

                    if !c.addSourceForm.fields.isEmpty || c.addSourceForm.sampleResponse != nil {
                        SourceInferredFieldsCard(allowAutoName: false)
                    }

                    Text("RSS and Atom feeds are read-only.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .readableContentWidth(640)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit RSS Feed" : "Add RSS Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        coordinator.addSourceForm.readOnly = true
                        coordinator.saveAddSource()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if coordinator.addSourceForm.editingId == nil {
                coordinator.addSourceForm = .defaults(for: .rss)
            }
            coordinator.addSourceForm.readOnly = true
        }
    }
}

// MARK: - Remote MCP Server Sheet

private struct AddMCPSourceSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var testing = false
    @State private var authMode: MCPAuthMode = .bearer
    @State private var customHeaderName = "X-API-Key"

    private enum MCPAuthMode: String, CaseIterable {
        case none = "None"
        case bearer = "Bearer"
        case header = "Header"
    }

    private var isEditing: Bool { coordinator.addSourceForm.editingId != nil }
    private var canSave: Bool {
        !coordinator.addSourceForm.url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var cardStroke: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    private func syncAuthHeader() {
        switch authMode {
        case .none:
            coordinator.addSourceForm.authHeader = ""
        case .bearer:
            coordinator.addSourceForm.authHeader = "Authorization: Bearer"
        case .header:
            let h = customHeaderName.trimmingCharacters(in: .whitespacesAndNewlines)
            coordinator.addSourceForm.authHeader = h.isEmpty ? "X-API-Key" : h
        }
    }

    private func loadAuthMode() {
        let h = coordinator.addSourceForm.authHeader.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.isEmpty {
            authMode = .none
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
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Server")
                        VStack(spacing: 12) {
                            SourceTextField(label: "Label", placeholder: "e.g. GitHub MCP", text: $c.addSourceForm.label)
                            SourceTextField(label: "Server URL (HTTPS)", placeholder: "https://mcp.example.com/mcp", text: $c.addSourceForm.url, mono: true)
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Authentication")
                        VStack(alignment: .leading, spacing: 12) {
                            Picker("Authentication", selection: $authMode) {
                                ForEach(MCPAuthMode.allCases, id: \.self) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: authMode) { _, _ in syncAuthHeader() }

                            switch authMode {
                            case .none:
                                Text("No credentials required for public MCP servers.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            case .bearer:
                                SourceTextField(
                                    label: isEditing ? "Bearer Token (leave blank to keep)" : "Bearer Token",
                                    placeholder: "Paste token…",
                                    text: $c.addSourceForm.token,
                                    mono: true,
                                    secure: true
                                )
                                Text("Sent in the Authorization: Bearer header.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            case .header:
                                SourceTextField(
                                    label: "Header Name",
                                    placeholder: "X-API-Key",
                                    text: $customHeaderName,
                                    mono: true
                                )
                                .onChange(of: customHeaderName) { _, _ in syncAuthHeader() }
                                SourceTextField(
                                    label: isEditing ? "API Key (leave blank to keep)" : "API Key",
                                    placeholder: "Paste key…",
                                    text: $c.addSourceForm.token,
                                    mono: true,
                                    secure: true
                                )
                            }
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Safety")
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Read-Only (Recommended)")
                                    .font(.system(size: 16, weight: .medium))
                                Text("Blocks write tools from widgets")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: $c.addSourceForm.readOnly)
                                .labelsHidden()
                                .tint(Color(hex: 0x16A34A))
                        }
                        .padding(16)
                        .sourceFormCard(stroke: cardStroke)
                    }

                    Button {
                        testing = true
                        syncAuthHeader()
                        Task { await coordinator.testAddSourceForm(); testing = false }
                    } label: {
                        if testing {
                            Label("Testing…", systemImage: "server.rack")
                        } else {
                            Label("Test & Discover Tools", systemImage: "server.rack")
                        }
                    }
                    .secondaryButtonStyle()
                    .disabled(testing || !canSave)

                    if let result = coordinator.addSourceForm.testResult {
                        SourceTestResultBanner(text: result)
                    }

                    if !c.addSourceForm.fields.isEmpty || c.addSourceForm.sampleResponse != nil {
                        SourceInferredFieldsCard(allowAutoName: true)
                    }

                    if !c.addSourceForm.readOnly && !c.addSourceForm.writes.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: "Write Tools (Require Confirmation)")
                            VStack(spacing: 0) {
                                ForEach(Array(c.addSourceForm.writes.enumerated()), id: \.element.name) { idx, w in
                                    HStack {
                                        Text(w.name)
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                        Spacer()
                                        PillBadge(text: "Confirm Write", tone: "amber")
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)
                                    if idx < c.addSourceForm.writes.count - 1 {
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                            .sourceFormCard(stroke: cardStroke)
                        }
                    }

                    Text("Credentials stay encrypted on this device in iOS Keychain.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .readableContentWidth(640)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle(isEditing ? "Edit Remote MCP Server" : "Add Remote MCP Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        syncAuthHeader()
                        coordinator.saveAddSource()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
            }
        }
        .onAppear {
            if coordinator.addSourceForm.editingId == nil {
                coordinator.addSourceForm = .defaults(for: .remoteMCP)
            }
            loadAuthMode()
        }
    }
}

// MARK: - Shared Private Subviews

private struct SourceTextField: View {
    var label: String
    var placeholder: String = ""
    @Binding var text: String
    var mono: Bool = false
    var secure: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .font(.system(size: mono ? 13 : 15, design: mono ? .monospaced : .default))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.06)))
        }
    }
}

private struct SourceTestResultBanner: View {
    var text: String

    var body: some View {
        let ok = text.hasPrefix("Connected") || text.contains("HTTP 2")
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
            Text(text).font(.system(size: 13))
            Spacer()
        }
        .foregroundStyle(ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626))
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill((ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626)).opacity(0.12))
        )
    }
}

private struct SourceInferredFieldsCard: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme
    @State private var namingWithAI = false
    var allowAutoName: Bool

    private var cardStroke: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    var body: some View {
        @Bindable var c = coordinator
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionLabel(text: "Fields for Widget AI (\(c.addSourceForm.fields.filter(\.enabled).count))")
                Spacer()
                if allowAutoName {
                    Button {
                        namingWithAI = true
                        Task {
                            await coordinator.refineAddSourceFieldsWithAI(silent: false)
                            namingWithAI = false
                        }
                    } label: {
                        Label(namingWithAI ? "Naming…" : "Auto-Name", systemImage: "sparkles")
                    }
                    .smallOutlineButton()
                    .disabled(namingWithAI)
                }
            }

            VStack(spacing: 10) {
                ForEach(c.addSourceForm.fields.indices, id: \.self) { idx in
                    let fieldBinding = $c.addSourceForm.fields[idx]
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Toggle("", isOn: fieldBinding.enabled)
                                .labelsHidden()
                                .tint(Color(hex: 0x16A34A))
                            TextField("fieldName", text: fieldBinding.name)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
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
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
                }

                Button {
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
                } label: {
                    Label("Add Custom Field", systemImage: "plus")
                }
                .smallOutlineButton()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .sourceFormCard(stroke: cardStroke)
        }
    }
}

private extension View {
    func sourceFormCard(stroke: Color) -> some View {
        background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(stroke, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
