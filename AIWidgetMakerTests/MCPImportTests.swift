import XCTest
@testable import SharedKit
@testable import AIWidgetMaker

final class MCPImportTests: XCTestCase {
    override func tearDown() {
        AppCoordinator.defaults.removeObject(forKey: "mcp.pendingImportId")
        AppCoordinator.defaults.removeObject(forKey: "mcp.importedWidgetMap")
        super.tearDown()
    }

    func testParseImportIDFromUniversalLinkAndCustomScheme() {
        XCTAssertEqual(AppCoordinator.parseImportID(from: URL(string: "https://aiwidgetmaker.app/open/abcDEF_123456")!), "abcDEF_123456")
        XCTAssertEqual(AppCoordinator.parseImportID(from: URL(string: "aiwidgetmaker://import?id=AbCdEfGh12345678")!), "AbCdEfGh12345678")
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "https://evil.example/open/abcDEF1234")!))
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "https://aiwidgetmaker.app/open/a")!))
    }

    func testDeepLinkDefersImportUntilOnboardingCompletes() {
        let coord = AppCoordinator()
        coord.onboarded = false
        coord.handleDeepLink(URL(string: "https://aiwidgetmaker.app/open/deferTest_1234")!)
        XCTAssertEqual(coord.pendingImportId, "deferTest_1234")
    }

    @MainActor
    func testImportSharedV2WidgetUpsertsInPlace() async throws {
        let coord = AppCoordinator()
        coord.onboarded = true
        coord.widgets = []
        AppCoordinator.defaults.removeObject(forKey: "mcp.importedWidgetMap")

        let baseSpec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        var firstState = WidgetRuntime.initialState(for: baseSpec, widgetId: baseSpec.id)
        firstState.values["cups"] = .number(5)

        let first = await coord.importSharedWidget(id: "upsertTest_1234") { _ in
            MCPImportPayload(id: "upsertTest_1234", title: baseSpec.title, spec: baseSpec, initialState: firstState)
        }
        XCTAssertNotNil(first)
        XCTAssertEqual(coord.widgets.count, 1)
        XCTAssertEqual(coord.widgets[0].state.values["cups"], .number(5))

        var updatedSpec = baseSpec
        updatedSpec.title = "Hydration Pro"
        updatedSpec.style.theme = .teal

        let second = await coord.importSharedWidget(id: "upsertTest_1234") { _ in
            MCPImportPayload(id: "upsertTest_1234", title: "Hydration Pro", spec: updatedSpec, initialState: nil)
        }
        XCTAssertEqual(coord.widgets.count, 1)
        XCTAssertEqual(second?.id, first?.id)
        XCTAssertEqual(coord.widgets[0].spec.title, "Hydration Pro")
        XCTAssertEqual(coord.widgets[0].spec.style.theme, .teal)
        XCTAssertEqual(coord.widgets[0].state.values["cups"], .number(5))
    }

    @MainActor
    func testPrepareExternalAIEditCopyMapsWidget() async throws {
        let coord = AppCoordinator()
        let spec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        let widget = StudioWidget(spec: spec, state: WidgetRuntime.initialState(for: spec, widgetId: spec.id))
        coord.widgets = [widget]

        let prompt = await coord.prepareExternalAIEditCopy(widgetId: widget.id) { title, _, _ in
            MCPCreatedImport(
                id: "editId_123456",
                title: title,
                editToken: "secretTok_999",
                importURL: "https://aiwidgetmaker.app/open/editId_123456",
                expiresAt: "2026-12-24 14:00:00"
            )
        }
        XCTAssertTrue(prompt?.contains("id: editId_123456") == true)
        XCTAssertTrue(prompt?.contains("edit_token: secretTok_999") == true)
        let map = AppCoordinator.defaults.dictionary(forKey: "mcp.importedWidgetMap") as? [String: String]
        XCTAssertEqual(map?["editId_123456"], widget.id)
    }
}
