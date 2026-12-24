import Foundation
import SharedKit

extension AppCoordinator {
    public var connectedProviders: [AIProviderConfig] {
        let visible = Set(FeatureFlags.visibleProviders)
        return providers.filter { p in
            guard visible.contains(p.providerId) else { return false }
            let k = KeychainStore.read(key: p.providerId.keychainKey)
            return (k != nil && !(k?.isEmpty ?? true)) || (p.providerId == .custom && p.connected)
        }
    }

    public func activeProviderWithKey() -> AIProviderConfig? {
        let connected = connectedProviders
        if let selected = selectedBYOKProviderId,
           let match = connected.first(where: { $0.providerId == selected }) {
            return match
        }
        return connected.first
    }

    public func hasConnectedBYOK() -> Bool { activeProviderWithKey() != nil }

    public func selectActiveProvider(_ providerId: AIProviderID, builderModel: String? = nil) {
        mode = .byok
        selectedBYOKProviderId = providerId
        if let builderModel,
           let i = providers.firstIndex(where: { $0.providerId == providerId }) {
            providers[i].builderModel = builderModel
            persistProviders()
        }
    }

    public func refreshProviderConnectivity() {
        for i in providers.indices {
            let key = KeychainStore.read(key: providers[i].providerId.keychainKey)
            if providers[i].providerId == .custom {
                providers[i].connected = (key?.isEmpty == false) || !providers[i].availableModels.isEmpty
            } else {
                providers[i].connected = (key?.isEmpty == false)
            }
        }
    }

    func applyServerAIConfig(_ cfg: PublicAIConfigResponse) {
        remoteConfig = RemoteAppConfig(from: cfg)
        if !remoteConfig.hostedAIEnabled && mode == .credits {
            mode = .byok
        } else if remoteConfig.defaultEngine == "byok" && Self.defaults.string(forKey: "aiMode") == nil {
            mode = .byok
        }
        for entry in cfg.providers {
            guard let i = providers.firstIndex(where: { $0.providerId == entry.id }) else { continue }
            let options = entry.models.map {
                AIModelOption(id: $0.id, displayName: $0.label, tier: $0.tier, note: $0.note)
            }
            if !options.isEmpty && providers[i].modelsLoadedAt == nil {
                providers[i].availableModels = options
                if providers[i].builderModel.isEmpty || !options.contains(where: { $0.id == providers[i].builderModel }) {
                    providers[i].builderModel = entry.defaultModel
                }
            }
        }
    }

    @MainActor
    public func refreshAIConfig() async {
        guard let cfg = try? await WidgetGenerationClient().fetchAIConfig() else { return }
        applyServerAIConfig(cfg)
        persistProviders()
    }

    func loadPersistedProviders() {
        guard let data = Self.defaults.data(forKey: "byok.providerConfigs"),
              let saved = try? JSONDecoder().decode([AIProviderConfig].self, from: data) else {
            return
        }
        let byId = Dictionary(uniqueKeysWithValues: saved.map { ($0.providerId, $0) })
        providers = AIProviderID.allCases.map { pid in
            var cfg = byId[pid] ?? AIProviderConfig(providerId: pid)
            if cfg.availableModels.isEmpty && pid != .custom {
                cfg.availableModels = AIProviderConfig.seedModels(for: pid)
            }
            if cfg.builderModel.isEmpty {
                cfg.builderModel = AIProviderConfig.pickDefaultBuilder(from: cfg.availableModels, provider: pid)
            }
            return cfg
        }
    }

    func persistProviders() {
        if let data = try? JSONEncoder().encode(providers) {
            Self.defaults.set(data, forKey: "byok.providerConfigs")
        }
    }

    @MainActor
    public func syncWidgetAICredits() async {
        guard HostedCreditsAIClient().isConfigured else { return }
        guard HostedCreditsAIClient.isSignedIn else {
            isSignedInWithApple = false
            credits = 0
            return
        }
        do {
            let serverBalance = try await HostedCreditsAIClient().fetchBalance()
            isSignedInWithApple = true
            credits = serverBalance
        } catch AIServiceError.signInRequired {
            isSignedInWithApple = false
            credits = 0
        } catch {
            // Keep cached balance when offline.
        }
    }

    @MainActor
    public func completeAppleSignIn(identityToken: String, rawNonce: String, resumePaywall: Bool) async throws {
        let result = try await HostedCreditsAIClient().authenticateWithApple(
            identityToken: identityToken,
            rawNonce: rawNonce
        )
        isSignedInWithApple = true
        credits = result.balance
        if result.creditsGranted > 0 {
            addLedger(type: "grant", title: "Starter Credits", meta: "Just now · Sign in with Apple", delta: result.creditsGranted)
        }
        reloadWidgets()
        if resumePaywall {
            activeSheet = .paywall
        } else if let rebuildId = pendingLegacyRebuildId {
            pendingLegacyRebuildId = nil
            await rebuildLegacyWidget(rebuildId)
        } else if let pending = pendingStudioPrompt {
            pendingStudioPrompt = nil
            submitStudioPrompt(pending)
        }
    }

    public func signOutWidgetAI() {
        HostedCreditsAIClient.clearSession()
        isSignedInWithApple = false
        credits = 0
        toast = "Signed out of Widget AI"
        reloadWidgets()
    }

    @MainActor
    public func deleteWidgetAIAccount() async {
        do {
            try await HostedCreditsAIClient().deleteAccount()
            isSignedInWithApple = false
            credits = 0
            toast = "Widget AI account deleted"
            reloadWidgets()
        } catch {
            HostedCreditsAIClient.clearSession()
            isSignedInWithApple = false
            credits = 0
            toast = "Could not reach server — signed out locally"
        }
    }

    public func canAffordBuild(isEdit: Bool = false) -> Bool {
        guard isSignedInWithApple else { return false }
        return mode == .byok ? hasConnectedBYOK() : credits >= CreditCost.cost(tier: .builder, mode: .credits, isEdit: isEdit)
    }
}
