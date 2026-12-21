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
        let u1 = URL(string: "https://aiwidgetmaker.app/open/abcDEF_123456")!
        XCTAssertEqual(AppCoordinator.parseImportID(from: u1), "abcDEF_123456")

        let u2 = URL(string: "https://www.aiwidgetmaker.app/open/xyz-98765432")!
        XCTAssertEqual(AppCoordinator.parseImportID(from: u2), "xyz-98765432")

        let u3 = URL(string: "aiwidgetmaker://import?id=AbCdEfGh12345678")!
        XCTAssertEqual(AppCoordinator.parseImportID(from: u3), "AbCdEfGh12345678")

        // Reject invalid hosts, paths, and IDs
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "https://evil.example/open/abcDEF1234")!))
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "https://aiwidgetmaker.app/privacy")!))
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "https://aiwidgetmaker.app/open/a")!))
        XCTAssertNil(AppCoordinator.parseImportID(from: URL(string: "aiwidgetmaker://open?widgetId=w-123")!))
    }

    func testParseImportIDFromUserInput() {
        XCTAssertEqual(
            AppCoordinator.parseImportID(fromUserInput: "  https://aiwidgetmaker.app/open/valid_ID-1234  "),
            "valid_ID-1234"
        )
        XCTAssertEqual(
            AppCoordinator.parseImportID(fromUserInput: "aiwidgetmaker://import?id=valid_ID-1234"),
            "valid_ID-1234"
        )
        XCTAssertEqual(
            AppCoordinator.parseImportID(fromUserInput: "valid_ID-1234"),
            "valid_ID-1234"
        )
        XCTAssertNil(AppCoordinator.parseImportID(fromUserInput: "not a valid link!"))
        XCTAssertNil(AppCoordinator.parseImportID(fromUserInput: ""))
    }

    func testDeepLinkDefersImportUntilOnboardingCompletes() {
        let coord = AppCoordinator()
        coord.onboarded = false
        coord.handleDeepLink(URL(string: "https://aiwidgetmaker.app/open/deferTest_1234")!)
        XCTAssertEqual(coord.pendingImportId, "deferTest_1234")
        XCTAssertEqual(AppCoordinator.defaults.string(forKey: "mcp.pendingImportId"), "deferTest_1234")
    }

    @MainActor
    func testImportSharedWidgetUpsertsOnReimportAndPreservesSnapshot() async throws {
        let coord = AppCoordinator()
        coord.onboarded = true
        coord.widgets = []
        AppCoordinator.defaults.removeObject(forKey: "mcp.importedWidgetMap")

        let baseSpec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        let firstSnap = WidgetSnapshot(widgetId: baseSpec.id, numbers: ["cups": 5])

        let first = await coord.importSharedWidget(id: "upsertTest_1234") { _ in
            MCPImportPayload(id: "upsertTest_1234", title: baseSpec.title, spec: baseSpec, initialSnapshot: firstSnap)
        }
        XCTAssertNotNil(first)
        XCTAssertEqual(coord.widgets.count, 1)
        XCTAssertEqual(coord.activeView, .studio)
        XCTAssertEqual(coord.draftWidgetId, first?.id)
        XCTAssertEqual(coord.widgets[0].snapshot.numbers["cups"], 5)

        var updatedSpec = baseSpec
        updatedSpec.title = "Hydration Pro"
        updatedSpec.surfaceTheme = .teal

        let second = await coord.importSharedWidget(id: "upsertTest_1234") { _ in
            MCPImportPayload(id: "upsertTest_1234", title: "Hydration Pro", spec: updatedSpec, initialSnapshot: nil)
        }
        XCTAssertEqual(coord.widgets.count, 1, "Re-importing the same link must update in place")
        XCTAssertEqual(second?.id, first?.id)
        XCTAssertEqual(coord.widgets[0].spec.title, "Hydration Pro")
        XCTAssertEqual(coord.widgets[0].spec.surfaceTheme, .teal)
        XCTAssertEqual(coord.widgets[0].snapshot.numbers["cups"], 5, "Missing snapshot on update should keep prior data")
    }

    @MainActor
    func testImportSharedWidgetRejectsInvalidSpec() async throws {
        let coord = AppCoordinator()
        coord.onboarded = true
        coord.widgets = []

        var deepNode: WidgetNode = .text(content: "deep", style: .body, maxLines: nil, bindKey: nil, color: nil)
        for _ in 0..<7 {
            deepNode = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: [deepNode])
        }
        var badSpec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        badSpec.rootNode = deepNode

        let result = await coord.importSharedWidget(id: "badSpec_12345") { _ in
            MCPImportPayload(id: "badSpec_12345", title: "Bad", spec: badSpec, initialSnapshot: nil)
        }
        XCTAssertNil(result)
        XCTAssertTrue(coord.widgets.isEmpty)
        XCTAssertEqual(coord.toast, MCPImportError.invalidPayload.errorDescription)
    }

    func testBuildExternalAIEditPromptIncludesSpecAndInstructions() throws {
        let coord = AppCoordinator()
        let spec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        let widget = StudioWidget(spec: spec, snapshot: WidgetSnapshot(widgetId: spec.id, numbers: ["cups": 3]))
        coord.widgets = [widget]

        let prompt = coord.buildExternalAIEditPrompt(widget.id)
        XCTAssertNotNil(prompt)
        XCTAssertTrue(prompt!.contains("create_widget"))
        XCTAssertTrue(prompt!.contains(widget.title))
        XCTAssertTrue(prompt!.contains("Changes I want:"))
    }

    @MainActor
    func testPrepareExternalAIEditCopyCreatesShortPromptAndMapsWidget() async throws {
        let coord = AppCoordinator()
        let spec = try SeedTemplates.decode(SeedTemplates.waterJSON)
        let widget = StudioWidget(spec: spec, snapshot: WidgetSnapshot(widgetId: spec.id, numbers: ["cups": 4]))
        coord.widgets = [widget]

        let prompt = await coord.prepareExternalAIEditCopy(widgetId: widget.id) { title, _, _ in
            MCPCreatedImport(
                id: "editId_123456",
                title: title,
                editToken: "secretTok_999",
                importURL: "https://aiwidgetmaker.app/open/editId_123456",
                expiresAt: "2026-12-22 14:00:00"
            )
        }
        XCTAssertNotNil(prompt)
        XCTAssertTrue(prompt!.contains("id: editId_123456"))
        XCTAssertTrue(prompt!.contains("edit_token: secretTok_999"))
        XCTAssertTrue(prompt!.contains("get_widget"))
        XCTAssertTrue(prompt!.contains("update_widget"))
        XCTAssertFalse(prompt!.contains("rootNode"), "Short prompt must not dump raw widget JSON")

        let map = AppCoordinator.defaults.dictionary(forKey: "mcp.importedWidgetMap") as? [String: String]
        XCTAssertEqual(map?["editId_123456"], widget.id, "Must map temp import ID back to original local widget")
    }
}
