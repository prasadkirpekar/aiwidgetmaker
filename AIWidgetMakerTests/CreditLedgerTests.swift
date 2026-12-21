import XCTest
@testable import SharedKit
@testable import AIWidgetMaker

final class CreditLedgerTests: XCTestCase {
    func testStarterGrantOnce5() {
        let defaults = UserDefaults(suiteName: "test.credits.\(UUID().uuidString)")!
        let (b1, g1) = CreditLedgerLogic.ensureStarterGrant(balance: 0, defaults: defaults)
        XCTAssertTrue(g1); XCTAssertEqual(b1, 5)
        let (b2, g2) = CreditLedgerLogic.ensureStarterGrant(balance: b1, defaults: defaults)
        XCTAssertFalse(g2); XCTAssertEqual(b2, 5)
    }

    func testCosts() throws {
        XCTAssertEqual(CreditCost.cost(tier: .builder, mode: .credits), 1)
        XCTAssertEqual(CreditCost.cost(tier: .refresh, mode: .credits), 1)
        XCTAssertEqual(CreditCost.cost(tier: .builder, mode: .byok), 0)
        XCTAssertEqual(CreditCost.cost(tier: .refresh, mode: .byok), 0)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 5, tier: .builder, mode: .credits), 4)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 4, tier: .refresh, mode: .credits), 3)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 3, tier: .builder, mode: .byok), 3)
    }

    func testInsufficientThrowsAndBalanceUnchanged() {
        XCTAssertThrowsError(try CreditLedgerLogic.deduct(balance: 0, tier: .builder, mode: .credits)) { err in
            guard let ce = err as? CreditsError, case .insufficientCredits(let required, let balance) = ce else {
                return XCTFail("expected insufficientCredits, got \(err)")
            }
            XCTAssertEqual(required, 1); XCTAssertEqual(balance, 0)
        }
    }

    func testStoreKitPackCatalog() {
        XCTAssertEqual(StoreKitCreditsManager.fallbackPacks.map(\.credits), [60, 240, 800])
        XCTAssertEqual(StoreKitCreditsManager.fallbackPacks.map(\.productID), [
            "app.aiwidgetmaker.credits.300", "app.aiwidgetmaker.credits.1200", "app.aiwidgetmaker.credits.4000",
        ])
    }
}
