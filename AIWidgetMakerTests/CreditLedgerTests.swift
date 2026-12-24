import XCTest
@testable import SharedKit
@testable import AIWidgetMaker

final class CreditLedgerTests: XCTestCase {
    func testStarterGrantOnce9() {
        let defaults = UserDefaults(suiteName: "test.credits.\(UUID().uuidString)")!
        let (b1, g1) = CreditLedgerLogic.ensureStarterGrant(balance: 0, defaults: defaults)
        XCTAssertTrue(g1); XCTAssertEqual(b1, 9)
        let (b2, g2) = CreditLedgerLogic.ensureStarterGrant(balance: b1, defaults: defaults)
        XCTAssertFalse(g2); XCTAssertEqual(b2, 9)
    }

    func testCosts() throws {
        XCTAssertEqual(CreditCost.cost(tier: .builder, mode: .credits, isEdit: false), 3)
        XCTAssertEqual(CreditCost.cost(tier: .builder, mode: .credits, isEdit: true), 1)
        XCTAssertEqual(CreditCost.cost(tier: .refresh, mode: .credits), 1)
        XCTAssertEqual(CreditCost.cost(tier: .builder, mode: .byok, isEdit: false), 0)
        XCTAssertEqual(CreditCost.cost(tier: .refresh, mode: .byok), 0)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 9, tier: .builder, mode: .credits, isEdit: false), 6)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 6, tier: .builder, mode: .credits, isEdit: true), 5)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 5, tier: .refresh, mode: .credits), 4)
        XCTAssertEqual(try CreditLedgerLogic.deduct(balance: 3, tier: .builder, mode: .byok), 3)
    }

    func testInsufficientThrowsAndBalanceUnchanged() {
        XCTAssertThrowsError(try CreditLedgerLogic.deduct(balance: 2, tier: .builder, mode: .credits, isEdit: false)) { err in
            guard let ce = err as? CreditsError, case .insufficientCredits(let required, let balance) = ce else {
                return XCTFail("expected insufficientCredits, got \(err)")
            }
            XCTAssertEqual(required, 3); XCTAssertEqual(balance, 2)
        }
    }

    func testStoreKitPackCatalog() {
        XCTAssertEqual(StoreKitCreditsManager.fallbackPacks.map(\.credits), [60, 240, 800])
        XCTAssertEqual(StoreKitCreditsManager.fallbackPacks.map(\.productID), [
            "app.aiwidgetmaker.credits.300", "app.aiwidgetmaker.credits.1200", "app.aiwidgetmaker.credits.4000",
        ])
    }
}
