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

    func testRemoteConfigDecodingAndLegacyFallback() throws {
        let fullJSON = """
        {
          "format": 2,
          "costs": { "build": 4, "edit": 2 },
          "starterCredits": 6,
          "features": {
            "hostedAIEnabled": false,
            "hostedAISalesEnabled": true,
            "showPausedBanner": true,
            "byokEnabled": true,
            "mcpEnabled": true,
            "customSourcesEnabled": false,
            "defaultEngine": "byok"
          },
          "packs": [
            { "id": "pack-300", "productId": "app.aiwidgetmaker.credits.300", "credits": 30, "title": "Starter", "subtitle": "7 builds", "badge": null }
          ],
          "banner": {
            "id": "pause-1",
            "title": "Widget AI paused",
            "message": "Use BYOK or MCP.",
            "tone": "warning",
            "ctaLabel": "Open Settings",
            "ctaAction": "byok"
          },
          "links": {
            "chatgptPluginUrl": "https://chatgpt.example/plugin"
          },
          "providers": []
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PublicAIConfigResponse.self, from: fullJSON)
        let rc = RemoteAppConfig(from: decoded)
        XCTAssertFalse(rc.hostedAIEnabled)
        XCTAssertFalse(rc.hostedAISalesEnabled)
        XCTAssertTrue(rc.showPausedBanner)
        XCTAssertTrue(rc.byokEnabled)
        XCTAssertFalse(rc.customSourcesEnabled)
        XCTAssertEqual(rc.buildCost, 4)
        XCTAssertEqual(rc.editCost, 2)
        XCTAssertEqual(rc.starterCredits, 6)
        XCTAssertEqual(rc.packs.count, 1)
        XCTAssertEqual(rc.packs[0].credits, 30)
        XCTAssertEqual(rc.banner?.id, "pause-1")
        XCTAssertEqual(rc.chatgptPluginUrl, "https://chatgpt.example/plugin")

        let legacyJSON = """
        { "format": 2, "providers": [] }
        """.data(using: .utf8)!
        let legacyDecoded = try JSONDecoder().decode(PublicAIConfigResponse.self, from: legacyJSON)
        let legacyRC = RemoteAppConfig(from: legacyDecoded)
        XCTAssertTrue(legacyRC.hostedAIEnabled)
        XCTAssertTrue(legacyRC.hostedAISalesEnabled)
        XCTAssertFalse(legacyRC.showPausedBanner)
        XCTAssertEqual(legacyRC.buildCost, CreditCost.newBuild)
        XCTAssertEqual(legacyRC.packs.count, 3)
    }

    @MainActor
    func testCoordinatorSwitchesToBYOKWhenHostedDisabled() {
        let coord = AppCoordinator()
        coord.mode = .credits
        let cfg = PublicAIConfigResponse(
            format: 2,
            providers: [],
            features: .init(
                hostedAIEnabled: false,
                hostedAISalesEnabled: false,
                byokEnabled: true,
                mcpEnabled: true,
                customSourcesEnabled: true,
                defaultEngine: "byok"
            )
        )
        coord.applyServerAIConfig(cfg)
        XCTAssertFalse(coord.remoteConfig.hostedAIEnabled)
        XCTAssertFalse(coord.remoteConfig.hostedAISalesEnabled)
        XCTAssertEqual(coord.mode, .byok)
    }
}
