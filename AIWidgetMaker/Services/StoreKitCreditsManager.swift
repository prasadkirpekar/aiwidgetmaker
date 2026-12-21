import Foundation
import StoreKit
import Observation
import SharedKit

// LLD §8 — StoreKit 2 CONSUMABLES only (zero subscriptions): 60 / 240 / 800 credits.
// Purchase verifies the JWS with the Widget AI proxy when configured; in local
// StoreKit-configuration builds the verified transaction itself is the source
// of truth and credits are applied locally before finish().
@Observable
public final class StoreKitCreditsManager {
    public struct Pack: Identifiable, Sendable {
        public var id: String
        public var productID: String
        public var credits: Int
        public var title: String
        public var subtitle: String
        public var priceLabel: String
        public var badge: String?
    }

    public static let fallbackPacks: [Pack] = [
        Pack(id: "pack-300", productID: "app.aiwidgetmaker.credits.300", credits: 60, title: "Starter Pack · 60 Credits", subtitle: "Build or edit 60 AI widgets", priceLabel: "$1.99", badge: nil),
        Pack(id: "pack-1200", productID: "app.aiwidgetmaker.credits.1200", credits: 240, title: "Creator Pack · 240 Credits", subtitle: "Best value — 240 AI builds & edits", priceLabel: "$4.99", badge: "Best Value"),
        Pack(id: "pack-4000", productID: "app.aiwidgetmaker.credits.4000", credits: 800, title: "Power Pack · 800 Credits", subtitle: "800 AI builds & edits", priceLabel: "$9.99", badge: nil),
    ]
    public static let productIDs = fallbackPacks.map(\.productID)

    public var products: [Product] = []
    public var isPurchasing = false
    public var lastError: String?

    /// Callback wired by AppCoordinator to persist a ledger row + update balance.
    /// Third arg `serverSynced`: when true, balance was already synced via `onServerBalanceSynced`.
    public var onCreditsGranted: ((Int, String, Bool) -> Void)?
    /// Callback wired by AppCoordinator when the server returns an authoritative balance.
    public var onServerBalanceSynced: ((Int) -> Void)?

    private var updatesTask: Task<Void, Never>?

    public init() {}

    public func startListening() {
        guard updatesTask == nil else { return }
        updatesTask = Task.detached { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
    }

    public func loadProducts() async {
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            if !loaded.isEmpty { products = loaded }
        } catch {
            lastError = FriendlyError.message(for: error) // fallback packs remain displayed
        }
    }

    public func priceLabel(for pack: Pack) -> String {
        products.first(where: { $0.id == pack.productID })?.displayPrice ?? pack.priceLabel
    }

    @discardableResult
    public func purchase(pack: Pack) async -> Bool {
        isPurchasing = true; lastError = nil
        defer { isPurchasing = false }
        do {
            var loaded = products.first(where: { $0.id == pack.productID })
            if loaded == nil {
                loaded = try? await Product.products(for: [pack.productID]).first
            }
            guard let product = loaded else {
                // No Storefront product (unsigned build): keep the paywall demo honest
                // by reporting the store is unavailable instead of granting free credits.
                lastError = "Purchases aren't available right now. Please try again shortly."
                return false
            }
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    if markTransactionProcessedIfNew(transaction.id) {
                        await credit(jws: verification.jwsRepresentation, pack: pack)
                    }
                    await transaction.finish()
                    return true
                case .unverified(_, let error):
                    lastError = "Couldn't verify your purchase with Apple. Please try again."
                    _ = error
                    return false
                }
            case .userCancelled:
                return false
            case .pending:
                lastError = "Purchase is pending approval."
                return false
            @unknown default:
                return false
            }
        } catch {
            lastError = FriendlyError.message(for: error)
            return false
        }
    }

    @MainActor
    public func restorePurchases() async -> String {
        do {
            try await AppStore.sync()
            return "Synced with App Store"
        } catch {
            lastError = FriendlyError.message(for: error)
            return "Couldn't restore purchases right now. Please try again."
        }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        switch result {
        case .verified(let transaction):
            if let pack = Self.fallbackPacks.first(where: { $0.productID == transaction.productID }),
               markTransactionProcessedIfNew(transaction.id) {
                await credit(jws: result.jwsRepresentation, pack: pack)
            }
            await transaction.finish()
        case .unverified(_, _):
            break
        }
    }

    private func credit(jws: String, pack: Pack) async {
        // Verify with Widget AI when configured (idempotent by transaction id).
        var serverBalance: Int?
        if HostedCreditsAIClient().isConfigured {
            serverBalance = try? await HostedCreditsAIClient().verifyIAP(jws: jws)
        }
        await MainActor.run {
            if let bal = serverBalance {
                onServerBalanceSynced?(bal)
                onCreditsGranted?(pack.credits, "Purchased \(pack.title)", true)
            } else {
                onCreditsGranted?(pack.credits, "Purchased \(pack.title)", false)
            }
        }
    }

    private func markTransactionProcessedIfNew(_ txId: UInt64) -> Bool {
        let key = "storekit.processedTxIds"
        let idStr = String(txId)
        var existing = AppGroupStore.defaults.stringArray(forKey: key) ?? []
        guard !existing.contains(idStr) else { return false }
        existing.append(idStr)
        if existing.count > 200 { existing.removeFirst(existing.count - 200) }
        AppGroupStore.defaults.set(existing, forKey: key)
        return true
    }
}
