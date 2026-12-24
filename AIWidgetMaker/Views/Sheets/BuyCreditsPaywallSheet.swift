import SwiftUI
import SharedKit

// LLD §9.2H.4 / §8 — Consumable packs only. Legal footer verbatim (LLD §8.3).
struct BuyCreditsPaywallSheet: View {
    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.dismiss) private var dismiss
    @State private var purchasing = false

    private var availablePacks: [StoreKitCreditsManager.Pack] {
        coordinator.remoteConfig.packs
    }

    private var selectedPack: StoreKitCreditsManager.Pack {
        availablePacks.first(where: { $0.id == coordinator.selectedPackId }) ?? availablePacks[min(1, availablePacks.count - 1)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    PillBadge(text: "No Subscriptions · Credits Never Expire", tone: "green")
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(coordinator.credits) \(coordinator.credits == 1 ? "Credit" : "Credits") Remaining").font(.system(size: 22, weight: .heavy))
                        Text("Includes \(coordinator.remoteConfig.starterCredits) free credits on sign-in").font(.system(size: 14)).foregroundStyle(.secondary)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.08)))

                    if !coordinator.remoteConfig.hostedAISalesEnabled {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "info.circle.fill")
                            Text("New credit pack purchases are temporarily paused. Use your own API key or ChatGPT, Claude, or Gemini MCP for free.")
                                .font(.system(size: 13))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color(hex: 0xD97706))
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xD97706).opacity(0.12)))
                    }

                    VStack(spacing: 8) {
                        ForEach(availablePacks) { pack in
                            let sel = coordinator.selectedPackId == pack.id
                            let shortTitle = pack.title.components(separatedBy: " · ").first ?? pack.title
                            let creditsLabel = "\(pack.credits.formatted()) credits"
                            Button { coordinator.selectedPackId = pack.id } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 8) {
                                            Text(shortTitle).font(.system(size: 16, weight: .bold)).lineLimit(1)
                                            if let badge = pack.badge { PillBadge(text: badge, tone: "blue") }
                                        }
                                        Text("\(creditsLabel) · \(pack.subtitle)")
                                            .font(.system(size: 13))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 8)
                                    Text(coordinator.storeKit.priceLabel(for: pack))
                                        .font(.system(size: 18, weight: .bold))
                                        .monospacedDigit()
                                }
                                .padding(14)
                                .background(RoundedRectangle(cornerRadius: 14).fill(sel ? Color(hex: 0x2563EB).opacity(0.12) : Color.secondary.opacity(0.08)))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(sel ? Color(hex: 0x2563EB) : .clear, lineWidth: 2))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                            }.buttonStyle(.plain)
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Credit Usage Breakdown").font(.system(size: 14, weight: .bold))
                        Text("• \(coordinator.remoteConfig.buildCost) credits to build a new widget with Widget AI\n• \(coordinator.remoteConfig.editCost) \(coordinator.remoteConfig.editCost == 1 ? "credit" : "credits") to edit or tweak an existing widget\n• Templates & manual customization are always free")
                            .font(.system(size: 14)).foregroundStyle(.secondary)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.08)))

                    if let err = coordinator.storeKit.lastError {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.circle.fill")
                            Text(err).font(.system(size: 13))
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(Color(hex: 0xDC2626))
                        .padding(11)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0xDC2626).opacity(0.12)))
                    }

                    if coordinator.remoteConfig.hostedAISalesEnabled {
                        Button(purchasing ? "Purchasing…" : (coordinator.isSignedInWithApple ? "Purchase \(selectedPack.title) · \(coordinator.storeKit.priceLabel(for: selectedPack))" : "Sign in with Apple to Purchase")) {
                            if !coordinator.isSignedInWithApple {
                                coordinator.activeSheet = .appleSignIn(resumePaywall: true)
                                return
                            }
                            purchasing = true
                            Task {
                                let ok = await coordinator.storeKit.purchase(pack: selectedPack)
                                purchasing = false
                                if ok { dismiss() }
                            }
                        }.primaryButtonStyle().disabled(purchasing)
                    }

                    Button("Use your own API key (Free)") {
                        coordinator.mode = .byok
                        dismiss()
                        coordinator.path.append(.byokProvider(providerId: "anthropic"))
                    }.secondaryButtonStyle()

                    Button("Restore Purchases") {
                        Task {
                            let msg = await coordinator.storeKit.restorePurchases()
                            coordinator.toastMessage(msg)
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x2563EB))
                    .frame(maxWidth: .infinity, minHeight: 40)

                    Text("Payment charged to Apple ID account at confirmation. Consumable credits never expire and do not renew automatically.")
                        .font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .padding(.bottom, 24)
                }
                .padding(16)
            }
            .navigationTitle("Widget AI Credits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .task { await coordinator.storeKit.loadProducts() }
    }
}

// MARK: - Canvas Previews
#Preview("Buy Credits") {
    BuyCreditsPaywallSheet()
        .environment(PreviewSupport.make())
}

