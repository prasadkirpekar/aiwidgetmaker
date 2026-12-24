import SwiftUI
import SharedKit

struct StudioSourcesMenu: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        let available = coordinator.enabledStudioSources
        let activeCount = available.filter { !coordinator.studioExcludedSourceIds.contains($0.id) }.count
        Menu {
            if available.isEmpty {
                Text("No live data sources enabled")
            } else {
                Section("Included in AI Prompt") {
                    ForEach(available, id: \.id) { src in
                        let included = !coordinator.studioExcludedSourceIds.contains(src.id)
                        Button {
                            coordinator.toggleStudioSource(id: src.id)
                        } label: {
                            if included {
                                Label("\(src.name) (\(src.kind))", systemImage: "checkmark")
                            } else {
                                Text("\(src.name) (\(src.kind))")
                            }
                        }
                    }
                }
            }
            Divider()
            Button {
                coordinator.path.append(.dataSources)
            } label: {
                Label("Manage Data Sources…", systemImage: "externaldrive.connected.to.line.below")
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "cylinder.split.1x2")
                    .font(.system(size: 11, weight: .semibold))
                Text("Sources (\(activeCount))")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(activeCount > 0 ? Color.primary : Color.secondary)
            .padding(.horizontal, 9)
            .frame(minHeight: 28)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .overlay(Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        }
        .accessibilityLabel("Select Data Sources")
    }
}

struct StudioModelMenu: View {
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        let activeProvider = coordinator.activeProviderWithKey()
        let connected = coordinator.connectedProviders
        let labelText: String = {
            if coordinator.mode == .byok {
                if let p = activeProvider {
                    return p.builderModel.isEmpty ? p.providerId.displayName : p.builderModel
                }
                return "Add API Key"
            }
            return coordinator.isSignedInWithApple ? "Widget AI · \(coordinator.credits)" : "Widget AI"
        }()

        Menu {
            if !connected.isEmpty {
                Section("Your API Keys") {
                    ForEach(connected) { provider in
                        let isActiveProvider = coordinator.mode == .byok && activeProvider?.providerId == provider.providerId
                        if provider.availableModels.count > 1 {
                            let topId = AIProviderConfig.pickDefaultBuilder(from: provider.availableModels, provider: provider.providerId)
                            Menu {
                                ForEach(displayedModels(for: provider)) { option in
                                    let isSelected = isActiveProvider && provider.builderModel == option.id
                                    let menuTitle = option.id == topId ? "\(option.displayName) · Recommended" : option.displayName
                                    Button {
                                        coordinator.selectActiveProvider(provider.providerId, builderModel: option.id)
                                    } label: {
                                        if isSelected {
                                            Label(menuTitle, systemImage: "checkmark")
                                        } else {
                                            Text(menuTitle)
                                        }
                                    }
                                }
                                Divider()
                                Button {
                                    coordinator.selectActiveProvider(provider.providerId)
                                    coordinator.activeView = .settings
                                    coordinator.settingsPath = [.aiProvider, .byokProvider(providerId: provider.providerId.rawValue)]
                                } label: {
                                    Label("All \(provider.providerId.displayName) Models…", systemImage: "list.bullet")
                                }
                            } label: {
                                if isActiveProvider {
                                    Label(provider.providerId.displayName, systemImage: "checkmark")
                                } else {
                                    Text(provider.providerId.displayName)
                                }
                            }
                        } else {
                            let modelSuffix = provider.builderModel.isEmpty ? "" : " · \(provider.builderModel)"
                            Button {
                                coordinator.selectActiveProvider(provider.providerId)
                            } label: {
                                if isActiveProvider {
                                    Label("\(provider.providerId.displayName)\(modelSuffix)", systemImage: "checkmark")
                                } else {
                                    Text("\(provider.providerId.displayName)\(modelSuffix)")
                                }
                            }
                        }
                    }
                }
            }
            if coordinator.remoteConfig.hostedAIEnabled {
                Section("Widget AI") {
                    Button {
                        coordinator.mode = .credits
                    } label: {
                        let creditsLabel = coordinator.isSignedInWithApple
                            ? "Widget AI (\(coordinator.credits) credits left)"
                            : "Widget AI"
                        if coordinator.mode == .credits {
                            Label(creditsLabel, systemImage: "checkmark")
                        } else {
                            Text(creditsLabel)
                        }
                    }
                }
            }
            Divider()
            Button {
                coordinator.activeView = .settings
                coordinator.settingsPath = [.aiProvider]
            } label: {
                Label("AI Provider Settings…", systemImage: "slider.horizontal.3")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: (coordinator.mode == .byok && activeProvider != nil) ? "cpu" : "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                Text(labelText)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .opacity(0.7)
            }
            .foregroundStyle(coordinator.mode == .byok && activeProvider == nil ? Color(hex: 0xDC2626) : Color.primary)
            .padding(.horizontal, 9)
            .frame(minHeight: 28)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .overlay(Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 1))
        }
        .accessibilityLabel("Select AI Model")
    }

    private func displayedModels(for provider: AIProviderConfig) -> [AIModelOption] {
        let tiers = AIProviderConfig.groupedModelsByTier(provider.availableModels, provider: provider.providerId)
        var curated = Array((tiers.recommended + tiers.balanced).prefix(6))
        if curated.isEmpty {
            curated = Array(provider.availableModels.prefix(6))
        }
        if !provider.builderModel.isEmpty,
           !curated.contains(where: { $0.id == provider.builderModel }),
           let selectedOption = provider.availableModels.first(where: { $0.id == provider.builderModel }) {
            curated.insert(selectedOption, at: 0)
        }
        return curated
    }
}
