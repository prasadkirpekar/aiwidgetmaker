import Foundation
import SharedKit

extension AppCoordinator {
    // MARK: Credits / AI gating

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

    func loadPersistedProviders() {
        guard let data = Self.defaults.data(forKey: "byok.providerConfigs"),
              let saved = try? JSONDecoder().decode([AIProviderConfig].self, from: data) else {
            return
        }
        let byId = Dictionary(uniqueKeysWithValues: saved.map { ($0.providerId, $0) })
        providers = AIProviderID.allCases.map { pid in
            var cfg = byId[pid] ?? AIProviderConfig(providerId: pid)
            if pid == .gemini && !cfg.builderModel.isEmpty && !cfg.builderModel.lowercased().hasPrefix("gemini-") {
                cfg.availableModels = []
                cfg.builderModel = ""
                cfg.refreshModel = ""
                cfg.modelsLoadedAt = nil
            }
            if cfg.builderModel.isEmpty && !cfg.availableModels.isEmpty {
                cfg.builderModel = AIProviderConfig.pickDefaultBuilder(from: cfg.availableModels, provider: pid)
            }
            if cfg.refreshModel.isEmpty && !cfg.availableModels.isEmpty {
                cfg.refreshModel = AIProviderConfig.pickDefaultRefresh(from: cfg.availableModels, provider: pid)
            }
            return cfg
        }
    }

    func persistProviders() {
        if let data = try? JSONEncoder().encode(providers) {
            Self.defaults.set(data, forKey: "byok.providerConfigs")
        }
    }

    /// Spends credits (or logs a $0 BYOK row). Throws with balance unchanged if insufficient.
    public func spend(tier: AITaskTier, title: String, isEdit: Bool = false) throws {
        dailyCallsUsed += 1
        DailyCallTracker.record()
        if mode == .byok {
            let prov = activeProviderWithKey()
            let displayTitle = title.hasSuffix("(Own Key)") ? title : title + " (Own Key)"
            addLedger(type: "byok", title: displayTitle, meta: "Just now · \(prov?.builderModel ?? "Own Key")", delta: 0)
            return
        }
        let cost = CreditCost.cost(tier: tier, mode: mode, isEdit: isEdit)
        credits = try CreditLedgerLogic.deduct(balance: credits, cost: cost)
        addLedger(type: tier == .builder ? "build" : "refresh", title: title, meta: "Just now · Widget AI", delta: -cost)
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
            // Even if offline or token expired, clear local session on explicit delete
            HostedCreditsAIClient.clearSession()
            isSignedInWithApple = false
            credits = 0
            toast = "Could not reach server — signed out locally"
        }
    }

    public func canAffordBuild(isEdit: Bool = false) -> Bool {
        mode == .byok ? hasConnectedBYOK() : credits >= CreditCost.cost(tier: .builder, mode: .credits, isEdit: isEdit)
    }

}
