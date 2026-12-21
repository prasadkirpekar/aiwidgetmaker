import SwiftUI
import SharedKit
import UIKit

// LLD §9.2G.1 — BYOK Key & Live Model Picker (Keychain, Test & Fetch Models, model radios).
struct BYOKProviderDetailView: View {
    @Environment(AppCoordinator.self) private var coordinator
    var providerId: String
    @State private var keyText = ""
    @State private var showKey = false
    @State private var endpoint = ""
    @State private var testing = false
    @State private var loaded = false
    @State private var modelSearch = ""

    private var provider: AIProviderConfig {
        coordinator.providers.first(where: { $0.providerId.rawValue == providerId }) ?? AIProviderConfig(providerId: .anthropic)
    }
    private var providerIndex: Int {
        coordinator.providers.firstIndex(where: { $0.providerId.rawValue == providerId }) ?? 0
    }
    private var filteredModels: [AIModelOption] {
        let q = modelSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return provider.availableModels }
        return provider.availableModels.filter {
            $0.id.lowercased().contains(q) || $0.displayName.lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                keyCard
                if provider.availableModels.count > 6 {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Filter \(provider.availableModels.count) models...", text: $modelSearch)
                            .font(.system(size: 15))
                            .autocapitalization(.none)
                        if !modelSearch.isEmpty {
                            Button { modelSearch = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                                    .frame(width: 36, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12).frame(minHeight: 42)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(uiColor: .secondarySystemGroupedBackground)))
                }
                HStack {
                    SectionLabel(text: "Model")
                    Spacer()
                    if (provider.connected || provider.providerId == .custom) && !testing {
                        Button("Refresh") {
                            saveKey()
                            fetchModels()
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x2563EB))
                    }
                }
                modelList(options: filteredModels, selected: provider.builderModel, badge: "Selected", badgeTone: "blue", isBuilder: true)
                Text("Models load directly from \(provider.providerId.displayName). Your API key stays private on this device.")
                    .font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    Button("Save Key") {
                        saveKey()
                        if !keyText.trimmingCharacters(in: .whitespaces).isEmpty || (provider.providerId == .custom && !endpoint.trimmingCharacters(in: .whitespaces).isEmpty) {
                            fetchModels()
                        }
                    }
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: 13).fill(Color(hex: 0x2563EB)))
                    Button("Remove Key") {
                        coordinator.removeProviderKey(providerId: providerId); keyText = ""
                    }.font(.system(size: 16, weight: .semibold)).foregroundStyle(Color(hex: 0xDC2626))
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .background(RoundedRectangle(cornerRadius: 13).fill(Color(hex: 0xDC2626).opacity(0.12)))
                }
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("\(provider.providerId.displayName) Key & Models")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") {
                    saveKey()
                    if !keyText.trimmingCharacters(in: .whitespaces).isEmpty || (provider.providerId == .custom && !endpoint.trimmingCharacters(in: .whitespaces).isEmpty) {
                        fetchModels()
                    }
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .onAppear {
            if !loaded {
                loaded = true
                keyText = KeychainStore.read(key: provider.providerId.keychainKey) ?? ""
                endpoint = provider.endpoint
                if provider.availableModels.isEmpty && (provider.connected || (provider.providerId == .custom && !endpoint.trimmingCharacters(in: .whitespaces).isEmpty)) {
                    fetchModels()
                }
            }
        }
    }

    private var statusBadge: (text: String, tone: String) {
        if provider.keyError != nil {
            return ("Invalid Key", "red")
        }
        if provider.connected && provider.lastTested != nil {
            return ("Connected", "green")
        }
        if provider.connected {
            return ("Key Saved", "amber")
        }
        return ("Not Configured", "muted")
    }

    private var keyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("API Key").font(.system(size: 16, weight: .bold))
                    Text("Stored privately on this device").font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer()
                PillBadge(text: statusBadge.text, tone: statusBadge.tone)
            }
            HStack(spacing: 8) {
                Group {
                    if showKey {
                        TextField("Paste \(provider.providerId.displayName) API key...", text: $keyText)
                    } else {
                        SecureField("Paste \(provider.providerId.displayName) API key...", text: $keyText)
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .font(.system(size: 16, design: .monospaced))
                .padding(.horizontal, 12).frame(minHeight: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.10)))
                Button(showKey ? "Hide" : "Show") { showKey.toggle() }
                    .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(minHeight: 40)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
            }
            if provider.providerId == .custom {
                VStack(alignment: .leading, spacing: 6) {
                    TextField("HTTPS tunnel or LAN IP (e.g. http://192.168.1.10:11434/v1)", text: $endpoint)
                        .font(.system(size: 14, design: .monospaced)).textInputAutocapitalization(.never).autocorrectionDisabled(true)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.10)))
                    Text("Local Ollama requires a LAN IP (Local Network permission) or HTTPS/Tailscale URL — localhost refers to the iPhone itself.")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                PasteButton(payloadType: String.self) { items in
                    if let paste = items.first?.trimmingCharacters(in: .whitespacesAndNewlines), !paste.isEmpty {
                        keyText = paste
                    }
                }
                .labelStyle(.titleOnly)
                .tint(Color(hex: 0x2563EB))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                Button(testing ? "Fetching Models…" : "Test & Fetch Models") {
                    saveKey()
                    fetchModels()
                }.smallSolidButton().disabled(testing)
            }
            if let tested = provider.lastTested, provider.keyError == nil {
                statusBanner(tested, ok: true)
            }
            if let err = provider.keyError {
                statusBanner("Action Needed: \(err)", ok: false)
            }
        }
        .padding(14).groupedCard()
    }

    private func fetchModels() {
        testing = true
        Task {
            await coordinator.testProviderKey(providerId: providerId)
            testing = false
        }
    }

    private func saveKey() {
        coordinator.saveProviderKey(
            providerId: providerId,
            key: keyText.trimmingCharacters(in: .whitespacesAndNewlines),
            endpoint: provider.providerId == .custom ? endpoint : nil
        )
    }

    private func statusBanner(_ text: String, ok: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
            Text(text).font(.system(size: 13, weight: .medium))
            Spacer()
        }
        .foregroundStyle(ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626))
        .padding(11)
        .background(RoundedRectangle(cornerRadius: 12).fill((ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626)).opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke((ok ? Color(hex: 0x16A34A) : Color(hex: 0xDC2626)).opacity(0.3), lineWidth: 1))
    }

    private func modelList(options: [AIModelOption], selected: String, badge: String, badgeTone: String, isBuilder: Bool) -> some View {
        VStack(spacing: 0) {
            if testing && options.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Fetching allowed models…")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 14).frame(minHeight: 54)
            } else if provider.availableModels.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text(provider.connected
                         ? "No allowed models loaded yet."
                         : "Add your API key and tap \"Test & Fetch Models\" to load models allowed for your key.")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                    if provider.connected || provider.providerId == .custom {
                        Button("Fetch Models") {
                            saveKey()
                            fetchModels()
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x2563EB))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            } else if options.isEmpty {
                Text("No models match \"\(modelSearch)\".")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            } else {
                ForEach(Array(options.enumerated()), id: \.element.id) { idx, option in
                    let checked = selected == option.id
                    Button {
                        coordinator.selectProviderModel(providerId: providerId, isBuilder: isBuilder, modelId: option.id)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text(option.displayName)
                                        .font(.system(size: 16, weight: .medium))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    if checked { PillBadge(text: badge, tone: badgeTone) }
                                }
                                if option.displayName != option.id {
                                    Text(option.id)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(checked ? Color(hex: 0x2563EB) : Color.secondary)
                        }
                        .padding(.horizontal, 14).frame(minHeight: 54)
                    }.buttonStyle(PressableRowStyle())
                    if idx < options.count - 1 { Divider().padding(.leading, 14) }
                }
            }
        }.groupedCard()
    }
}

extension View {
    func smallOutlineButton() -> some View {
        font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
    }
    func smallSolidButton() -> some View {
        font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85).foregroundStyle(.white).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: 0x2563EB)))
    }
}

// MARK: - Canvas Previews
#Preview("BYOK — Anthropic") {
    NavigationStack {
        BYOKProviderDetailView(providerId: "anthropic")
    }
    .environment(PreviewSupport.make())
}
#Preview("BYOK — Custom/Ollama") {
    NavigationStack {
        BYOKProviderDetailView(providerId: "custom")
    }
    .environment(PreviewSupport.make())
}

