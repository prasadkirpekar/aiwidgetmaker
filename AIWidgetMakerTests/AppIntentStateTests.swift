import XCTest
@testable import SharedKit

// LLD §11.2 — AppIntent snapshot mutations (pure SnapshotMutator logic the intents call).
final class AppIntentStateTests: XCTestCase {
    func testIncrementWater6to7PushesHistory() {
        var snap = SeedTemplates.canonicalSnapshot(for: SeedTemplates.canonical.first(where: { $0.id == "w-water" })!)
        XCTAssertEqual(snap.numbers["cups"], 6)
        SnapshotMutator.increment(&snap, counterKey: "cups", step: 1, maxValue: 12, wrapToZero: true)
        XCTAssertEqual(snap.numbers["cups"], 7)
        XCTAssertEqual(snap.undoStack, [CounterUndoEntry(key: "cups", previousValue: 6)])
        XCTAssertEqual(snap.strings["cupsLabel"], "7 of 8 cups")
        XCTAssertEqual(snap.strings["goalSubtitle"], "1 cup to goal")
    }

    func testIncrementWrapsAboveMax() {
        var snap = WidgetSnapshot(widgetId: "w-water", numbers: ["cups": 12, "goal": 8])
        SnapshotMutator.increment(&snap, counterKey: "cups", step: 1, maxValue: 12, wrapToZero: true)
        XCTAssertEqual(snap.numbers["cups"], 0)
    }

    func testUndoPickleballRestoresScore() {
        var snap = SeedTemplates.canonicalSnapshot(for: SeedTemplates.canonical.first(where: { $0.id == "w-pickleball" })!)
        SnapshotMutator.increment(&snap, counterKey: "wins", step: 1, maxValue: 99, wrapToZero: false)
        XCTAssertEqual(snap.numbers["wins"], 5)
        XCTAssertEqual(snap.strings["winPctLabel"], "Pickleball · 71% won")
        SnapshotMutator.undo(&snap)
        XCTAssertEqual(snap.numbers["wins"], 4)
        XCTAssertEqual(snap.numbers["losses"], 2)
        XCTAssertEqual(snap.strings["winPctLabel"], "Pickleball · 67% won")
    }

    func testToggleChecklistUpdatesRemainingLabel() {
        var snap = SeedTemplates.canonicalSnapshot(for: SeedTemplates.canonical.first(where: { $0.id == "w-launch" })!)
        XCTAssertEqual(snap.tasksRemaining, 2)
        SnapshotMutator.toggleChecklist(&snap, index: 1)
        XCTAssertTrue(snap.checklists["tasks"]?[1].done == true)
        XCTAssertEqual(snap.strings["tasksRemainingLabel"], "1 task left")
        XCTAssertEqual(snap.numbers["completedCount"], 2)
    }

    func testConfirmWriteRequiresTwoTapsWithin5Seconds() {
        let defaults = UserDefaults(suiteName: "test.confirmwrite.\(UUID().uuidString)")!
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let first = ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "send-msg", now: t0, defaults: defaults)
        XCTAssertEqual(first, .awaitingSecondTap)
        let second = ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "send-msg", now: t0.addingTimeInterval(3), defaults: defaults)
        XCTAssertEqual(second, .confirmed)
        // After confirmation the gate re-arms.
        let third = ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "send-msg", now: t0.addingTimeInterval(4), defaults: defaults)
        XCTAssertEqual(third, .awaitingSecondTap)
        // A tap after 5s does NOT confirm.
        let late = ConfirmWriteGate.evaluate(widgetId: "w-mcp", actionId: "send-msg", now: t0.addingTimeInterval(4 + 6), defaults: defaults)
        XCTAssertEqual(late, .awaitingSecondTap)
    }

    func testWidgetConfigQueryReturnsEmptyWhenIndexIsEmpty() {
        let resolved = WidgetConfigQuery.resolvePickerEntries(from: [])
        XCTAssertTrue(resolved.isEmpty)
    }

    func testWidgetConfigQueryRespectsVisibilityDeletionsAndCustomOrder() {
        let index = [
            WidgetIndexEntry(id: "w-custom-1", title: "Coffee Tracker", showInWidgetPicker: true),
            WidgetIndexEntry(id: "w-water", title: "Water Tracker", showInWidgetPicker: false),
            WidgetIndexEntry(id: "w-launch", title: "Launch Countdown", showInWidgetPicker: true)
        ]
        let resolved = WidgetConfigQuery.resolvePickerEntries(from: index)
        XCTAssertEqual(resolved.map(\.id), ["w-custom-1", "w-launch"])

        let entities = WidgetConfigQuery.resolveEntities(for: ["w-water", "w-custom-1", "w-deleted"], from: index)
        XCTAssertEqual(entities.map(\.id), ["w-water", "w-custom-1"])
        XCTAssertEqual(entities.first?.showInWidgetPicker, false)
    }

    func testUndoRestoresStepTenAndWrapToZero() {
        var snap = WidgetSnapshot(widgetId: "w-savings", numbers: ["saved": 450, "goal": 1000])
        SnapshotMutator.increment(&snap, counterKey: "saved", step: 10, maxValue: 1000, wrapToZero: false)
        XCTAssertEqual(snap.numbers["saved"], 460)
        SnapshotMutator.undo(&snap)
        XCTAssertEqual(snap.numbers["saved"], 450)

        var water = WidgetSnapshot(widgetId: "w-water", numbers: ["cups": 12, "goal": 8])
        SnapshotMutator.increment(&water, counterKey: "cups", step: 1, maxValue: 12, wrapToZero: true)
        XCTAssertEqual(water.numbers["cups"], 0)
        SnapshotMutator.undo(&water)
        XCTAssertEqual(water.numbers["cups"], 12)
    }

    func testIncrementDecimalStepsAndUndo() {
        var snap = WidgetSnapshot(widgetId: "w-coffee", numbers: ["goal": 4, "cups": 0.5])
        SnapshotMutator.increment(&snap, counterKey: "cups", step: 0.5, maxValue: 1.5, wrapToZero: true)
        XCTAssertEqual(snap.numbers["cups"], 1.0)
        SnapshotMutator.increment(&snap, counterKey: "cups", step: 1.0, maxValue: 1.5, wrapToZero: true)
        XCTAssertEqual(snap.numbers["cups"], 0.0)
        SnapshotMutator.undo(&snap)
        XCTAssertEqual(snap.numbers["cups"], 1.0)
        SnapshotMutator.undo(&snap)
        XCTAssertEqual(snap.numbers["cups"], 0.5)
    }

    func testNamedChecklistsToggleIndependently() {
        var snap = WidgetSnapshot(
            widgetId: "w-lists",
            checklists: [
                "tasks": [ChecklistEntry(label: "Main", done: false)],
                "groceries": [ChecklistEntry(label: "Milk", done: false), ChecklistEntry(label: "Eggs", done: true)]
            ]
        )
        SnapshotMutator.toggleChecklist(&snap, itemsKey: "groceries", index: 0)
        XCTAssertEqual(snap.checklists["groceries"]?.first?.done, true)
        XCTAssertEqual(snap.checklists["tasks"]?.first?.done, false)
    }

    func testSnapshotInterpolatorResolvesTokens() {
        let snap = WidgetSnapshot(
            widgetId: "w-read",
            strings: ["author": "Ada"],
            numbers: ["pages": 120, "goal": 300, "cups": 1.5],
            checklists: ["tasks": [ChecklistEntry(label: "Ch 1", done: true), ChecklistEntry(label: "Ch 2", done: false)]]
        )
        let resolved = SnapshotInterpolator.resolve("{author}: {pages}/{goal} pages, {cups} cups, {tasksRemaining} left, {unknown}", snapshot: snap)
        XCTAssertEqual(resolved, "Ada: 120/300 pages, 1.5 cups, 1 left, {unknown}")
    }

    func testIncrementMinValueClampsFloor() {
        var snap = WidgetSnapshot(widgetId: "w-stepper", numbers: ["sets": 1])
        SnapshotMutator.increment(&snap, counterKey: "sets", step: -2, minValue: 0, maxValue: 10, wrapToZero: false)
        XCTAssertEqual(snap.numbers["sets"], 0)
    }

    func testToggleFlagCycleStateAndSetState() {
        var snap = WidgetSnapshot(widgetId: "w-controls")
        XCTAssertFalse(SnapshotMutator.isFlagOn(snap, flagKey: "focus"))
        SnapshotMutator.toggleFlag(&snap, flagKey: "focus")
        XCTAssertTrue(SnapshotMutator.isFlagOn(snap, flagKey: "focus"))
        XCTAssertEqual(snap.numbers["focus"], 1)
        SnapshotMutator.toggleFlag(&snap, flagKey: "focus")
        XCTAssertFalse(SnapshotMutator.isFlagOn(snap, flagKey: "focus"))

        let opts = ["Calm", "Focus", "Hype"]
        SnapshotMutator.cycleState(&snap, stateKey: "mood", options: opts)
        XCTAssertEqual(snap.strings["mood"], "Calm")
        SnapshotMutator.cycleState(&snap, stateKey: "mood", options: opts)
        XCTAssertEqual(snap.strings["mood"], "Focus")
        SnapshotMutator.cycleState(&snap, stateKey: "mood", options: opts)
        XCTAssertEqual(snap.strings["mood"], "Hype")
        SnapshotMutator.cycleState(&snap, stateKey: "mood", options: opts)
        XCTAssertEqual(snap.strings["mood"], "Calm")

        SnapshotMutator.setState(&snap, stateKey: "mood", value: "Hype")
        XCTAssertEqual(snap.strings["mood"], "Hype")
    }

    func testRSSParserExtractsImagesAndFieldMap() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:media="http://search.yahoo.com/mrss/">
          <channel>
            <title>Design Daily</title>
            <item>
              <title>WidgetKit Image Guide</title>
              <link>https://example.com/post-1</link>
              <media:thumbnail url="https://cdn.example.com/thumb.jpg" />
            </item>
            <item>
              <title>Backup Enclosure</title>
              <link>https://example.com/post-2</link>
              <enclosure url="https://cdn.example.com/cover.png" type="image/png" />
            </item>
          </channel>
        </rss>
        """
        let feed = try XCTUnwrap(RSSFeedParser.parse(data: Data(xml.utf8)))
        XCTAssertEqual(feed.items.first?.imageURL, "https://cdn.example.com/thumb.jpg")
        XCTAssertEqual(feed.items.last?.imageURL, "https://cdn.example.com/cover.png")

        var snap = WidgetSnapshot(widgetId: "w-rss")
        RSSFeedParser.apply(feed, fieldMap: ["heroImg": "rss.latestImage"], to: &snap)
        XCTAssertEqual(snap.strings["latestImage"], "https://cdn.example.com/thumb.jpg")
        XCTAssertEqual(snap.strings["heroImg"], "https://cdn.example.com/thumb.jpg")
    }

    func testMediaCacheDownsampleImageStoreAndQRCode() throws {
        // Create a large 900x900 image and verify ImageIO downsamples to <= 360px.
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 900))
        let bigImage = renderer.image { ctx in
            UIColor.systemTeal.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 900, height: 900))
        }
        let pngData = try XCTUnwrap(bigImage.pngData())
        let downsampled = try XCTUnwrap(WidgetMediaCache.downsampleImage(data: pngData, maxPixelSize: 360))
        let resultImage = try XCTUnwrap(UIImage(data: downsampled))
        XCTAssertLessThanOrEqual(max(resultImage.size.width * resultImage.scale, resultImage.size.height * resultImage.scale), 361)

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("aiwm-imgtest-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let store = AppGroupStore(baseURL: tempDir)
        let key = WidgetMediaCache.imageCacheKey(urlString: "https://example.com/pic.png")
        store.saveImageData(downsampled, forKey: key)
        XCTAssertTrue(store.hasImageData(forKey: key))
        XCTAssertEqual(store.loadImageData(forKey: key), downsampled)

        let qr = WidgetMediaCache.generateQRCodeImage(from: "https://aiwidgetmaker.app")
        XCTAssertNotNil(qr)
    }

    func testWidgetConfigQuerySearchSubtitlesAndNilDefault() async throws {
        let nilDefault = await WidgetConfigQuery().defaultResult()
        XCTAssertNil(nilDefault, "New placed widgets should start unconfigured so iOS prompts to choose any widget.")

        let index = [
            WidgetIndexEntry(id: "w-1", title: "Coffee Tab", subtitle: "Local Storage", showInWidgetPicker: true),
            WidgetIndexEntry(id: "w-2", title: "Secret Hidden", subtitle: "API Token", showInWidgetPicker: false),
            WidgetIndexEntry(id: "w-3", title: "BTC Price", subtitle: "CoinGecko API", showInWidgetPicker: true),
        ]

        let allVisible = WidgetConfigQuery.resolveSearchEntities(matching: "", from: index)
        XCTAssertEqual(allVisible.map(\.id), ["w-1", "w-3"])
        XCTAssertEqual(allVisible.last?.subtitle, "CoinGecko API")

        let titleMatch = WidgetConfigQuery.resolveSearchEntities(matching: "coffee", from: index)
        XCTAssertEqual(titleMatch.map(\.id), ["w-1"])

        let subtitleMatch = WidgetConfigQuery.resolveSearchEntities(matching: "CoinGecko", from: index)
        XCTAssertEqual(subtitleMatch.map(\.id), ["w-3"])

        let hiddenMatch = WidgetConfigQuery.resolveSearchEntities(matching: "Secret", from: index)
        XCTAssertTrue(hiddenMatch.isEmpty)

        // Verify WidgetIndexEntry JSON round-trips with subtitle.
        let encoded = try JSONEncoder().encode(index)
        let decoded = try JSONDecoder().decode([WidgetIndexEntry].self, from: encoded)
        XCTAssertEqual(decoded, index)
    }

    func testConfirmWriteReadOnlyGuardBlocksMutatingTool() async {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("aiwm-confirmwrite-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let store = AppGroupStore(baseURL: tempDir)

        var spec = SeedTemplates.canonical[0]
        spec.id = "w-mcp-test"
        spec.dataSourceBindings = [WidgetDataBinding(sourceType: .remoteMCP, sourceId: "src-1", mcpToolName: "delete_issue", readOnly: true)]
        store.saveSpec(spec)
        store.saveSources([
            SharedDataSourceConfig(id: "src-1", kind: .remoteMCP, name: "Linear", url: "https://mcp.example.com/mcp", readOnly: true, enabled: true)
        ])

        let blocked = await ConfirmWriteGate.executeConfirmedMCPWrite(widgetId: "w-mcp-test", mcpToolName: "delete_issue", store: store)
        XCTAssertEqual(blocked, "Blocked · Read-only MCP")

        let unbound = await ConfirmWriteGate.executeConfirmedMCPWrite(widgetId: "w-missing", mcpToolName: "ping_tool", store: store)
        XCTAssertEqual(unbound, "Confirmed · ping_tool")
    }
}
