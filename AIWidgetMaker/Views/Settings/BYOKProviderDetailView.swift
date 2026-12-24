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
    @State private var showLightweightModels = false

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
                    SectionLabel(text: "Widget Builder Model")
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
                tieredModelPickerSection
                Text("Used only when designing or editing widgets. Background data refreshes automatically use a lightweight model, and your API key stays private on this device.")
                    .font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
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
            .readableContentWidth(680)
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
            HStack(spacing: 10) {
                Button {
                    if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines), !clip.isEmpty {
                        keyText = clip
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 13, weight: .semibold))
                        Text("Paste Key")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 12)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(uiColor: .tertiarySystemFill)))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(PressableRowStyle())

                Button(testing ? "Fetching Models…" : "Test & Fetch Models") {
                    saveKey()
                    fetchModels()
                }
                .smallSolidButton()
                .disabled(testing)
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

    @ViewBuilder
    private var tieredModelPickerSection: some View {
        let selected = provider.builderModel
        let tiers = AIProviderConfig.groupedModelsByTier(filteredModels, provider: provider.providerId)
        let topRecommendedId = AIProviderConfig.pickDefaultBuilder(from: provider.availableModels, provider: provider.providerId)
        let selectedIsLightweight = !selected.isEmpty && AIProviderConfig.modelQualityTier(for: AIModelOption(id: selected, tier: provider.availableModels.first(where: { $0.id == selected })?.tier), provider: provider.providerId) == .lightweight
        let isSearching = !modelSearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        if testing && provider.availableModels.isEmpty {
            HStack(spacing: 10) {
                ProgressView()
                Text("Fetching allowed models…")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14).frame(minHeight: 54).groupedCard()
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
            .padding(14).groupedCard()
        } else if filteredModels.isEmpty {
            Text("No models match \"\(modelSearch)\".")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14).groupedCard()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                if selectedIsLightweight {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Lightweight model selected — great for quick counters, though Recommended models produce much richer layouts and color craft.")
                            .font(.system(size: 13, weight: .medium))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Color(hex: 0xD97706))
                    .padding(11)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xD97706).opacity(0.11)))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color(hex: 0xD97706).opacity(0.28), lineWidth: 1))
                }

                if !tiers.recommended.isEmpty {
                    tierGroupCard(
                        header: "Recommended · Best Widget Design",
                        options: tiers.recommended,
                        selected: selected,
                        topRecommendedId: topRecommendedId,
                        defaultHintBadge: nil
                    )
                }

                if !tiers.balanced.isEmpty {
                    tierGroupCard(
                        header: "Balanced · Fast & Capable",
                        options: tiers.balanced,
                        selected: selected,
                        topRecommendedId: topRecommendedId,
                        defaultHintBadge: ("Fast", "muted")
                    )
                }

                if !tiers.lightweight.isEmpty {
                    let expanded = showLightweightModels || selectedIsLightweight || isSearching
                    VStack(spacing: 0) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                showLightweightModels.toggle()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text("Lightweight Models (\(tiers.lightweight.count))")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("Not for complex layouts")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if expanded {
                            Divider()
                            modelRows(
                                options: tiers.lightweight,
                                selected: selected,
                                topRecommendedId: topRecommendedId,
                                defaultHintBadge: ("Lite", "muted")
                            )
                        }
                    }
                    .groupedCard()
                }
            }
        }
    }

    private func tierGroupCard(
        header: String,
        options: [AIModelOption],
        selected: String,
        topRecommendedId: String,
        defaultHintBadge: (text: String, tone: String)?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(header.uppercased())
                .font(.system(size: 11.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
            modelRows(
                options: options,
                selected: selected,
                topRecommendedId: topRecommendedId,
                defaultHintBadge: defaultHintBadge
            )
            .groupedCard()
        }
    }

    private func modelRows(
        options: [AIModelOption],
        selected: String,
        topRecommendedId: String,
        defaultHintBadge: (text: String, tone: String)?
    ) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { idx, option in
                let checked = selected == option.id
                let isTopPick = option.id == topRecommendedId
                Button {
                    coordinator.selectProviderModel(providerId: providerId, isBuilder: true, modelId: option.id)
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(option.displayName)
                                    .font(.system(size: 16, weight: checked ? .semibold : .medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                if isTopPick {
                                    PillBadge(text: "Recommended", tone: "green")
                                } else if let hint = defaultHintBadge, !checked {
                                    PillBadge(text: hint.text, tone: hint.tone)
                                }
                                if checked {
                                    PillBadge(text: "Active", tone: "blue")
                                }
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
    }
}

extension View {
    func smallOutlineButton() -> some View {
        font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 40)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.10)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
    }
    func smallSolidButton() -> some View {
        font(.system(size: 14, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.85).foregroundStyle(.white).padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 42)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: 0x2563EB)))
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

