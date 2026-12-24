import XCTest
@testable import SharedKit

final class AppIntentStateTests: XCTestCase {
    func testIncrementWater6to7PushesUndo() {
        let spec = SeedTemplates.canonical.first(where: { $0.id == "w-water" })!
        var state = SeedTemplates.canonicalState(for: spec)
        XCTAssertEqual(state.values["cups"], .number(6))
        state = WidgetRuntime.applyAction(spec: spec, state: state, action: .increment(key: "cups", step: 1, wrap: true))
        XCTAssertEqual(state.values["cups"], .number(7))
        XCTAssertEqual(state.undo, [StateUndoEntry(key: "cups", previous: .number(6))])
        let derived = WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
        XCTAssertEqual(derived["remaining"], .number(1))
        XCTAssertEqual(derived["goalSubtitle"], .text("1 cups to goal"))
    }

    func testIncrementWrapsAboveMax() {
        let spec = SeedTemplates.canonical.first(where: { $0.id == "w-water" })!
        var state = SeedTemplates.canonicalState(for: spec)
        state.values["cups"] = .number(12)
        state = WidgetRuntime.applyAction(spec: spec, state: state, action: .increment(key: "cups", step: 1, wrap: true))
        XCTAssertEqual(state.values["cups"], .number(0))
    }

    func testUndoPickleballRestoresScoreAndDerivedPct() {
        let spec = SeedTemplates.canonical.first(where: { $0.id == "w-pickleball" })!
        var state = SeedTemplates.canonicalState(for: spec)
        state = WidgetRuntime.applyAction(spec: spec, state: state, action: .increment(key: "wins", step: 1))
        XCTAssertEqual(state.values["wins"], .number(5))
        let d1 = WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
        XCTAssertEqual(d1["winPct"], .number(71))
        state = WidgetRuntime.applyAction(spec: spec, state: state, action: .undo)
        XCTAssertEqual(state.values["wins"], .number(4))
        let d2 = WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
        XCTAssertEqual(d2["winPct"], .number(67))
    }

    func testToggleChecklistUpdatesDerivedCounts() {
        let spec = SeedTemplates.canonical.first(where: { $0.id == "w-launch" })!
        var state = SeedTemplates.canonicalState(for: spec)
        state = WidgetRuntime.applyAction(spec: spec, state: state, action: .toggleItem(key: "tasks", index: 1))
        let derived = WidgetRuntime.evaluateDerived(spec: spec, values: state.values)
        XCTAssertEqual(derived["doneCount"], .number(2))
        XCTAssertEqual(derived["leftCount"], .number(1))
        XCTAssertEqual(derived["tasksLeft"], .text("1 left"))
    }

    func testConfirmWriteRequiresTwoTapsWithin5Seconds() {
        let defaults = UserDefaults(suiteName: "test.confirmwrite.\(UUID().uuidString)")!
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "s:write", now: t0, defaults: defaults), .awaitingSecondTap)
        XCTAssertEqual(ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "s:write", now: t0.addingTimeInterval(3), defaults: defaults), .confirmed)
        XCTAssertEqual(ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "s:write", now: t0.addingTimeInterval(4), defaults: defaults), .awaitingSecondTap)
        XCTAssertEqual(ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "s:write", now: t0.addingTimeInterval(10), defaults: defaults), .awaitingSecondTap)
    }

    func testWidgetConfigQueryRespectsVisibilityAndOrder() {
        let index = [
            WidgetIndexEntry(id: "w-1", title: "Coffee", subtitle: "Local", showInWidgetPicker: true),
            WidgetIndexEntry(id: "w-2", title: "Hidden", subtitle: "Local", showInWidgetPicker: false),
            WidgetIndexEntry(id: "w-3", title: "Launch", subtitle: "Local", showInWidgetPicker: true),
        ]
        XCTAssertEqual(WidgetConfigQuery.resolvePickerEntries(from: index).map(\.id), ["w-1", "w-3"])
        XCTAssertEqual(WidgetConfigQuery.resolveSearchEntities(matching: "launch", from: index).map(\.id), ["w-3"])
    }

    func testConfirmWriteReadOnlyGuardBlocksMutatingTool() async {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("aiwm-cw-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let store = AppGroupStore(baseURL: tempDir)

        var spec = SeedTemplates.canonical[0]
        spec.id = "w-mcp-test"
        spec.sources = [WidgetSourceDecl(id: "lin", kind: "src_1", refresh: .manual)]
        store.saveSpec(spec)
        store.saveSources([
            SharedDataSourceConfig(id: "src_1", kind: .remoteMCP, name: "Linear", url: "https://mcp.example.com/mcp", readOnly: true, enabled: true)
        ])

        let blocked = await ConfirmWriteGate.executeConfirmedMCPWrite(
            widgetId: "w-mcp-test",
            sourceId: "lin",
            writeTool: "delete_issue",
            store: store
        )
        XCTAssertEqual(blocked, "Blocked · Read-only MCP")
    }

    func testRSSParserAndJSONPathExtractorsProduceTypedStateValues() throws {
        let xml = """
        <rss version="2.0"><channel>
          <title>Design Daily</title>
          <item><title>WidgetKit v2</title><link>https://example.com/1</link></item>
        </channel></rss>
        """
        let feed = try XCTUnwrap(RSSFeedParser.parse(data: Data(xml.utf8)))
        let fields = RSSFeedParser.asFields(feed)
        XCTAssertEqual(fields["feedTitle"], .text("Design Daily"))
        XCTAssertEqual(fields["latestTitle"], .text("WidgetKit v2"))
        XCTAssertEqual(fields["count"], .number(1))

        let json = Data(#"{"bitcoin":{"usd":94210.5},"items":[{"v":10},{"v":20}]}"#.utf8)
        XCTAssertEqual(JSONPathExtractor.extractField("$.bitcoin.usd", jsonData: json), .number(94210.5))
        XCTAssertEqual(JSONPathExtractor.extractField("$.items[*].v", jsonData: json), .series([10, 20]))
    }

    func testAppGroupStoreAppliesActionAtomicallyAndDetectsLegacySpec() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("aiwm-store-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = AppGroupStore(baseURL: dir)

        let water = SeedTemplates.canonical.first(where: { $0.id == "w-water" })!
        store.saveSpec(water)
        store.saveState(SeedTemplates.canonicalState(for: water))
        let updated = store.applyWidgetAction(widgetId: water.id, action: .increment(key: "cups", step: 1))
        XCTAssertEqual(updated?.values["cups"], .number(7))

        // Write a fake v1 spec on disk and ensure loadLegacySpec catches it without crashing
        let v1Data = Data(#"{"schemaVersion":1,"id":"w-old","title":"Old Widget","kind":"water"}"#.utf8)
        try v1Data.write(to: store.specURL(widgetId: "w-old"))
        XCTAssertNil(store.loadSpec(widgetId: "w-old"))
        let legacy = store.loadLegacySpec(widgetId: "w-old")
        XCTAssertEqual(legacy?.title, "Old Widget")
    }
}
