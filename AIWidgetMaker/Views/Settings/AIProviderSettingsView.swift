import SwiftUI
import SharedKit

struct AIProviderSettingsView: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.openURL) private var openURL

    private var visibleProviders: [AIProviderConfig] {
        coordinator.providers.filter { FeatureFlags.visibleProviders.contains($0.providerId) }
    }

    private var cardStrokeColor: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                engineSection
                if coordinator.remoteConfig.mcpEnabled {
                    externalAISection
                }
                if coordinator.remoteConfig.byokEnabled {
                    apiKeysSection
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 28)
            .readableContentWidth(680)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("AI Provider")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var externalAISection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Use with ChatGPT, Claude, or Gemini")
            VStack(spacing: 0) {
                externalAIRow(
                    title: "Add to ChatGPT",
                    subtitle: "Build widgets right inside ChatGPT",
                    urlString: coordinator.remoteConfig.chatgptPluginUrl
                )
                Divider().padding(.leading, 16)
                externalAIRow(
                    title: "Add to Claude",
                    subtitle: "Build widgets right inside Claude",
                    urlString: coordinator.remoteConfig.claudePluginUrl
                )
                Divider().padding(.leading, 16)
                externalAIRow(
                    title: "Add to Gemini",
                    subtitle: "Build widgets right inside Google Gemini",
                    urlString: coordinator.remoteConfig.geminiPluginUrl
                )
            }
            .settingsCard(stroke: cardStrokeColor)

            Text("Build widgets using your existing ChatGPT, Claude, or Gemini subscription, then tap the link to open them in Studio.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func externalAIRow(title: String, subtitle: String, urlString: String) -> some View {
        Button {
            if let url = URL(string: urlString) { openURL(url) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.primary)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
    }

    private var engineSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Engine")
            VStack(spacing: 0) {
                if coordinator.remoteConfig.hostedAIEnabled {
                    engineRow(
                        title: "Widget AI (Recommended)",
                        subtitle: "Built-in AI using credits — no setup needed",
                        isSelected: coordinator.mode == .credits
                    ) {
                        coordinator.mode = .credits
                    }
                    if coordinator.remoteConfig.byokEnabled {
                        Divider().padding(.leading, 16)
                    }
                }
                if coordinator.remoteConfig.byokEnabled {
                    engineRow(
                        title: "Own API Key",
                        subtitle: FeatureFlags.customLocalLLM
                            ? "Connect OpenAI, Anthropic, Gemini, or Ollama"
                            : "Connect OpenAI, Anthropic, or Google Gemini",
                        isSelected: coordinator.mode == .byok
                    ) {
                        coordinator.mode = .byok
                    }
                }
            }
            .settingsCard(stroke: cardStrokeColor)
        }
    }

    private func engineRow(
        title: String,
        subtitle: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x2563EB))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
        }
        .buttonStyle(PressableRowStyle())
    }

    private var apiKeysSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "API Keys")
            VStack(spacing: 0) {
                ForEach(Array(visibleProviders.enumerated()), id: \.element.providerId.rawValue) { idx, provider in
                    let status = statusInfo(for: provider)
                    Button {
                        coordinator.path.append(.byokProvider(providerId: provider.providerId.rawValue))
                    } label: {
                        HStack(spacing: 10) {
                            Text(provider.providerId == .custom ? "Custom / Ollama" : provider.providerId.displayName)
                                .font(.system(size: 16))
                                .foregroundStyle(Color.primary)
                                .lineLimit(1)
                            Spacer(minLength: 8)
                            Text(status.text)
                                .font(.system(size: 14))
                                .foregroundStyle(status.color)
                                .lineLimit(1)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                    }
                    .buttonStyle(PressableRowStyle())

                    if idx < visibleProviders.count - 1 {
                        Divider().padding(.leading, 16)
                    }
                }
            }
            .settingsCard(stroke: cardStrokeColor)

            Text("Your API keys are stored privately on this device.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private func statusInfo(for provider: AIProviderConfig) -> (text: String, color: Color) {
        if provider.keyError != nil {
            return ("Invalid Key", Color(hex: 0xDC2626))
        }
        if provider.connected && provider.lastTested != nil {
            return ("Connected", Color(hex: 0x16A34A))
        }
        if provider.connected {
            return ("Key Saved", Color(hex: 0xD97706))
        }
        return ("Not configured", .secondary)
    }
}

private extension View {
    func settingsCard(stroke: Color) -> some View {
        background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(uiColor: .secondarySystemGroupedBackground)))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(stroke, lineWidth: 0.5))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - Canvas Previews
#Preview("AI Provider — Widget AI") {
    NavigationStack {
        AIProviderSettingsView()
    }
    .environment(PreviewSupport.make())
}

#Preview("AI Provider — Own API Key") {
    NavigationStack {
        AIProviderSettingsView()
    }
    .environment(PreviewSupport.make { $0.mode = .byok })
}
