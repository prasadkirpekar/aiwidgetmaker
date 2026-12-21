import XCTest
@testable import SharedKit
@testable import AIWidgetMaker

final class WidgetSpecValidatorTests: XCTestCase {
    func testCanonicalFixturesValidate() throws {
        let specs = SeedTemplates.canonical
        XCTAssertEqual(Set(specs.map(\.id)), ["w-meeting", "w-launch", "w-pickleball", "w-water"])
        for spec in specs {
            XCTAssertNoThrow(try WidgetSpecValidator.validate(spec), "Fixture \(spec.id) must validate")
        }
    }

    func testFixturesRoundTripJSON() throws {
        for json in [SeedTemplates.meetingJSON, SeedTemplates.launchJSON, SeedTemplates.pickleballJSON, SeedTemplates.waterJSON] {
            let spec = try SeedTemplates.decode(json)
            let data = try JSONEncoder().encode(spec)
            let again = try JSONDecoder().decode(WidgetSpec.self, from: data)
            XCTAssertEqual(spec, again)
        }
    }

    func testDepthOverSixThrows() throws {
        var node: WidgetNode = .text(content: "deep", style: .body, maxLines: nil, bindKey: nil, color: nil)
        for _ in 0..<7 { node = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: [node]) }
        var spec = SeedTemplates.canonical[0]
        spec.rootNode = node
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec)) { err in
            if let e = err as? ValidationError, case .treeTooDeep = e {} else { return XCTFail("expected treeTooDeep, got \(err)") }
        }
    }

    func testTooManyNodesThrows() {
        let children = (0..<45).map { _ in WidgetNode.text(content: "x", style: .body, maxLines: nil, bindKey: nil, color: nil) }
        var spec = SeedTemplates.canonical[0]
        spec.rootNode = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: children)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec)) { err in
            if let e = err as? ValidationError, case .tooManyNodes = e {} else { return XCTFail("expected tooManyNodes, got \(err)") }
        }
    }

    func testInsecureAndUnlistedDomainThrow() {
        var spec = SeedTemplates.canonical[0]
        // http (not https) join URL
        spec.rootNode = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: [
            .actionButton(label: "Join", style: .whitePill, color: nil, action: .openURL(urlTemplate: "http://meet.google.com/x", domainHost: "meet.google.com")),
        ])
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec)) { err in
            if let e = err as? ValidationError, case .insecureURL = e {} else { return XCTFail("expected insecureURL, got \(err)") }
        }
        // https but host not allowlisted
        spec.rootNode = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: [
            .actionButton(label: "Go", style: .whitePill, color: nil, action: .openURL(urlTemplate: "https://evil.example.com/x", domainHost: "evil.example.com")),
        ])
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec)) { err in
            if let e = err as? ValidationError, case .domainNotAllowed = e {} else { return XCTFail("expected domainNotAllowed, got \(err)") }
        }
    }

    func testHealthKitForcesWhenUnlockedAndLocal() throws {
        var spec = SeedTemplates.canonical[0]
        spec.dataSourceBindings = [WidgetDataBinding(sourceType: .healthKit)]
        spec.refreshPolicy = WidgetRefreshPolicy(mode: .aiSummary, cadence: .autoIOS)
        let validated = try WidgetSpecValidator.validate(spec)
        XCTAssertEqual(validated.refreshPolicy.cadence, .whenUnlocked)
        XCTAssertEqual(validated.refreshPolicy.mode, .local)
    }

    func testURLHostSpoofingThrowsDomainNotAllowed() {
        var spec = SeedTemplates.canonical[0]
        spec.allowedDomains = ["meet.google.com"]
        spec.rootNode = .vStack(spacing: 4, alignment: "leading", surfaceColor: nil, children: [
            .actionButton(label: "Join", style: .whitePill, color: nil, action: .openURL(urlTemplate: "https://evil.example/x", domainHost: "meet.google.com")),
        ])
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec)) { err in
            if let e = err as? ValidationError, case .domainNotAllowed = e {} else { return XCTFail("expected domainNotAllowed, got \(err)") }
        }
    }

    func testNodeParameterBoundsThrow() {
        var spec = SeedTemplates.canonical[0]
        spec.rootNode = .dotMatrix(totalDots: 0, completedBindKey: "c", totalBindKey: "t", color: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
        spec.rootNode = .dotMatrix(totalDots: 25, completedBindKey: "c", totalBindKey: "t", color: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
        spec.rootNode = .grid(columns: 5, spacing: 8, children: [])
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
        spec.rootNode = .icon(sfSymbol: "", size: 16, color: nil, chip: false)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
        spec.rootNode = .actionButton(label: "+1", style: .primary, color: nil, action: .incrementCounter(counterKey: "c", step: 0, minValue: nil, maxValue: nil, wrapToZero: false))
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
        spec.rootNode = .barChart(valuesBindKey: "w", labelsBindKey: nil, maxBars: 7, color: nil, highlightColor: nil, barColors: Array(repeating: .cyan, count: 15))
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
    }

    func testDiscriminatedUnionEnvelopeAndSparseSpecDecode() throws {
        let json = """
        {
          "spec": {
            "schemaVersion": 2,
            "title": "Coffee Log",
            "surfaceTheme": "amber",
            "accessorySummary": { "title": "{cups}/{goal} cups", "sfSymbol": "cup.and.saucer.fill" },
            "rootNode": {
              "type": "vStack",
              "spacing": 8,
              "children": [
                { "type": "icon", "sfSymbol": "cup.and.saucer.fill", "size": 14 },
                { "type": "text", "content": "{cups} of {goal} cups", "style": "headline" },
                { "type": "progressBar", "valueBindKey": "cups", "goalBindKey": "goal", "label": "Daily" },
                { "type": "actionButton", "label": "+0.5", "action": { "type": "incrementCounter", "counterKey": "cups", "step": 0.5, "maxValue": 6.0 } }
              ]
            }
          },
          "initialSnapshot": {
            "numbers": { "goal": 4, "cups": 1.5 }
          }
        }
        """
        let result = try WidgetJSONParser.parseBuildResult(json)
        XCTAssertEqual(result.spec.title, "Coffee Log")
        XCTAssertEqual(result.spec.surfaceTheme, .amber)
        XCTAssertEqual(result.initialSnapshot?.widgetId, result.spec.id)
        XCTAssertEqual(result.initialSnapshot?.numbers["cups"], 1.5)

        // Bare WidgetSpec JSON without envelope is rejected.
        let bare = """
        {"title":"Simple","rootNode":{"type":"vStack","children":[{"type":"text","content":"Hi"}]}}
        """
        XCTAssertThrowsError(try WidgetJSONParser.parseBuildResult(bare))
    }

    func testSchemaNodesValidateAndRoundTrip() throws {
        var unsupportedVersion = SeedTemplates.canonical[0]
        unsupportedVersion.schemaVersion = 3
        XCTAssertThrowsError(try WidgetSpecValidator.validate(unsupportedVersion))

        let spec = WidgetSpec(
            schemaVersion: 2,
            id: "w-v2-test",
            title: "Multi-Color Dashboard",
            kind: .custom,
            surfaceTheme: .obsidian,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            backgroundGradientTo: .slate,
            accentColor: .mint,
            accessorySummary: AccessorySummarySpec(title: "{today}/{goal}", subtitle: "Active", sfSymbol: "flame.fill"),
            rootNode: .vStack(spacing: 8, alignment: "leading", surfaceColor: .indigo, children: [
                .icon(sfSymbol: "flame.fill", size: 16, color: .coral, chip: true),
                .divider,
                .progressBar(valueBindKey: "today", goalBindKey: "goal", label: "Target", color: .mint),
                .familyFilter(families: [.medium, .large], child: .barChart(valuesBindKey: "weekly", labelsBindKey: "days", maxBars: 7, color: .teal, highlightColor: .amber, barColors: [.cyan, .mint, .yellow])),
                .relativeDate(timestampBindKey: "target", style: .timer, fallbackText: "10:00", color: .amber),
                .scoreGrid(
                    left: ScoreTileSpec(label: "A", bindKey: "a", color: .cyan, action: .incrementCounter(counterKey: "a", step: 1, minValue: nil, maxValue: nil, wrapToZero: false)),
                    right: ScoreTileSpec(label: "B", bindKey: "b", color: .pink, action: .incrementCounter(counterKey: "b", step: 1, minValue: nil, maxValue: nil, wrapToZero: false))
                ),
                .checklist(itemsBindKey: "tasks", checkedColor: .green),
                .grid(columns: 2, spacing: 8, children: [
                    .text(content: "A", style: .body, maxLines: 1, bindKey: nil, color: .cyan),
                    .actionButton(label: "+0.5", style: .primary, color: .coral, action: .incrementCounter(counterKey: "today", step: 0.5, minValue: nil, maxValue: 10, wrapToZero: false))
                ])
            ])
        )
        let validated = try WidgetSpecValidator.validate(spec)
        let data = try JSONEncoder().encode(validated)
        let decoded = try JSONDecoder().decode(WidgetSpec.self, from: data)
        XCTAssertEqual(validated, decoded)
    }

    func testAllCompliantNewNodesAndActionsRoundTripAndValidate() throws {
        let json = """
        {
          "spec": {
            "schemaVersion": 2,
            "id": "w-all-new-nodes",
            "title": "All Compliant Nodes",
            "kind": "custom",
            "surfaceTheme": "obsidian",
            "accentColor": "cyan",
            "refreshPolicy": { "mode": "local", "cadence": "hourly" },
            "rootNode": {
              "type": "vStack",
              "spacing": 6,
              "children": [
                {
                  "type": "zStack",
                  "alignment": "bottomLeading",
                  "children": [
                    { "type": "image", "url": "https://example.com/photo.jpg", "height": 80, "cornerRadius": 10, "contentMode": "fill", "circular": false, "fallbackSymbol": "photo" },
                    { "type": "deltaBadge", "valueBindKey": "changePct", "suffix": "%" }
                  ]
                },
                {
                  "type": "hStack",
                  "spacing": 8,
                  "children": [
                    { "type": "qrCode", "content": "https://aiwidgetmaker.app", "size": 64 },
                    { "type": "mapSnapshot", "latitude": 37.7749, "longitude": -122.4194, "label": "SF HQ", "height": 64, "cornerRadius": 10 },
                    { "type": "activityRings", "size": 56, "rings": [
                      { "label": "Move", "valueBindKey": "move", "goalBindKey": "moveGoal", "color": "coral" },
                      { "label": "Steps", "valueBindKey": "steps", "goalBindKey": "stepGoal", "color": "green" }
                    ]}
                  ]
                },
                { "type": "sparkline", "valuesBindKey": "series", "color": "cyan", "filled": true, "height": 28 },
                { "type": "gauge", "valueBindKey": "cpu", "minValue": 0, "maxValue": 100, "label": "Load", "unitLabel": "%", "style": "linear", "color": "amber" },
                { "type": "heatmap", "valuesBindKey": "activity", "columns": 7, "color": "green" },
                { "type": "stackedBar", "height": 10, "showLegend": true, "segments": [
                  { "label": "Work", "valueBindKey": "workHrs", "color": "blue" },
                  { "label": "Rest", "valueBindKey": "restHrs", "color": "mint" }
                ]},
                { "type": "weekStrip", "highlightedDaysBindKey": "streakDays", "color": "cyan" },
                { "type": "miniCalendar", "highlightedDaysBindKey": "streakDays", "color": "indigo" },
                { "type": "toggleButton", "label": "Focus", "stateKey": "focusOn", "onLabel": "ON", "offLabel": "OFF", "icon": "moon.fill" },
                { "type": "stepper", "counterKey": "sets", "label": "Sets", "step": 1, "minValue": 0, "maxValue": 20, "unitLabel": "x", "color": "purple" },
                { "type": "quickAddRow", "counterKey": "water", "amounts": [100, 250, 500], "unitLabel": "ml", "maxValue": 4000, "color": "cyan" },
                { "type": "statePicker", "stateKey": "mood", "options": ["Calm", "Focus", "Hype"], "color": "amber" },
                { "type": "refreshButton", "label": "Sync", "color": "mint" },
                { "type": "actionButton", "label": "Cycle", "style": "subtle", "action": { "type": "cycleState", "stateKey": "mood", "options": ["Calm", "Focus"] } },
                { "type": "actionButton", "label": "Pick", "style": "subtle", "action": { "type": "setState", "stateKey": "mood", "value": "Calm" } },
                { "type": "actionButton", "label": "Flip", "style": "subtle", "action": { "type": "toggleFlag", "flagKey": "focusOn" } },
                { "type": "actionButton", "label": "Reload", "style": "subtle", "action": { "type": "refreshData" } }
              ]
            }
          },
          "initialSnapshot": {
            "strings": { "mood": "Calm" },
            "numbers": { "changePct": 4.2, "move": 420, "moveGoal": 600, "steps": 6500, "stepGoal": 8000, "cpu": 64, "workHrs": 6, "restHrs": 2, "sets": 3, "water": 750, "focusOn": 1 },
            "numberArrays": { "series": [10, 14, 12, 18, 22], "activity": [1, 3, 0, 4, 2, 5, 3], "streakDays": [1, 2, 4, 8, 15] }
          }
        }
        """
        let built = try WidgetJSONParser.parseBuildResult(json)
        let encoded = try JSONEncoder().encode(built.spec)
        let decoded = try JSONDecoder().decode(WidgetSpec.self, from: encoded)
        XCTAssertEqual(built.spec, decoded)
    }

    func testNewNodeValidationRejectsInvalidInputs() {
        var spec = SeedTemplates.canonical[0]

        spec.rootNode = .image(urlBindKey: nil, url: "http://insecure.example/img.jpg", width: nil, height: 80, cornerRadius: 8, contentMode: .fill, circular: false, fallbackSymbol: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .activityRings(rings: [
            ActivityRingSpec(label: "A", valueBindKey: "a", goalBindKey: "g", color: .red),
            ActivityRingSpec(label: "B", valueBindKey: "b", goalBindKey: "g", color: .green),
            ActivityRingSpec(label: "C", valueBindKey: "c", goalBindKey: "g", color: .blue),
            ActivityRingSpec(label: "D", valueBindKey: "d", goalBindKey: "g", color: .cyan),
        ], size: 60)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .stackedBar(segments: [StackedBarSegmentSpec(label: "OnlyOne", valueBindKey: "x", color: .blue)], height: 10, showLegend: true)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .quickAddRow(counterKey: "x", amounts: [1, 2, 3, 4, 5], unitLabel: nil, maxValue: nil, color: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .statePicker(stateKey: "s", options: ["OnlyOne"], color: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .gauge(valueBindKey: "v", minValue: 50, maxValue: 50, label: nil, unitLabel: nil, style: .arc, color: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))

        spec.rootNode = .mapSnapshot(latBindKey: nil, lonBindKey: nil, latitude: 120, longitude: 0, label: nil, width: nil, height: nil, cornerRadius: nil)
        XCTAssertThrowsError(try WidgetSpecValidator.validate(spec))
    }

    func testSnapshotContextSummaryAndOfflineCompilerAndExportImport() throws {
        let snap = WidgetSnapshot(
            widgetId: "w-ctx",
            strings: ["headline": "$42.8K MRR", "status": "Peak"],
            numbers: ["changePct": 4.2, "goals": 3],
            stringArrays: ["bullets": ["API healthy", "P95 45ms"]],
            numberArrays: ["series": [34.0, 38.5, 42.8]],
            checklists: ["tasks": [ChecklistEntry(label: "Deploy", done: true), ChecklistEntry(label: "Monitor", done: false)]]
        )
        let summary = AISystemPrompt.snapshotContextSummary(spec: SeedTemplates.canonical[0], snapshot: snap)
        XCTAssertTrue(summary.contains("$42.8K MRR"))
        XCTAssertTrue(summary.contains("changePct=4.2"))
        XCTAssertTrue(summary.contains("[x] Deploy"))
        XCTAssertTrue(summary.contains("series=[34, 38.5, 42.8]"))

        let meeting = try LocalWidgetCompiler.compile(prompt: "morning meeting brief", currentSpec: nil)
        XCTAssertEqual(meeting.spec.kind, .meeting)
        let launch = try LocalWidgetCompiler.compile(prompt: "launch countdown", currentSpec: nil)
        XCTAssertEqual(launch.spec.kind, .launch)
        let water = try LocalWidgetCompiler.compile(prompt: "daily water ring", currentSpec: nil)
        XCTAssertEqual(water.spec.kind, .water)
        let custom = try LocalWidgetCompiler.compile(prompt: "custom focus tracker", currentSpec: nil)
        XCTAssertEqual(custom.spec.kind, .custom)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(WidgetBuildResult(spec: water.spec, initialSnapshot: water.initialSnapshot))
        let reimported = try WidgetJSONParser.parseBuildResult(String(decoding: data, as: UTF8.self))
        XCTAssertEqual(reimported.spec.title, water.spec.title)
        XCTAssertEqual(reimported.initialSnapshot?.numbers["goal"], water.initialSnapshot?.numbers["goal"])
    }

    func testCompactPromptsAndFeatureFlagPruning() {
        let buildContract = AISystemPrompt.contract(isEdit: false)
        let editContract = AISystemPrompt.contract(isEdit: true)
        let repairContract = AISystemPrompt.repairContract

        // Disabled v1.2 / removed features must be omitted.
        let forbidden = ["remoteMCP", "restToken", "healthKit", "openMeteo", "openAskAI", "refreshButton", "confirmableWrite", "refreshData"]
        for token in forbidden {
            XCTAssertFalse(buildContract.contains(token), "buildContract should omit \(token)")
            XCTAssertFalse(editContract.contains(token), "editContract should omit \(token)")
        }

        // New v1.1 customizer fields must be included.
        for field in ["fontDesign", "borderStyle", "backgroundPattern", "gradientDirection", "preferredFamily"] {
            XCTAssertTrue(buildContract.contains(field), "buildContract missing \(field)")
            XCTAssertTrue(editContract.contains(field), "editContract missing \(field)")
        }

        // Edit contract is shorter than build contract (no 1-shot example) and instructs merge patch.
        XCTAssertLessThan(editContract.count, buildContract.count)
        XCTAssertTrue(editContract.contains("specPatch"))
        XCTAssertTrue(editContract.contains("snapshotPatch"))
        XCTAssertFalse(buildContract.contains("specPatch"))
        XCTAssertLessThan(repairContract.count, 700)

        print("TOKEN_METRICS buildChars=\(buildContract.count) editChars=\(editContract.count) repairChars=\(repairContract.count)")
    }

    func testCompactSpecJSONLosslessRoundTrip() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        var totalRaw = 0
        var totalCompact = 0

        for spec in SeedTemplates.canonical {
            let rawData = try encoder.encode(spec)
            let compact = AISystemPrompt.compactSpecJSON(spec)
            totalRaw += rawData.count
            totalCompact += compact.utf8.count
            XCTAssertLessThan(compact.utf8.count, rawData.count, "compactSpecJSON should shrink \(spec.id)")

            let decoded = try decoder.decode(WidgetSpec.self, from: Data(compact.utf8))
            XCTAssertEqual(decoded, spec, "Round-trip mismatch for \(spec.id)")
        }

        let avgReductionPct = totalRaw > 0 ? (1.0 - Double(totalCompact) / Double(totalRaw)) * 100.0 : 0.0
        print(String(format: "SPEC_METRICS templates=%d rawBytes=%d compactBytes=%d reductionPct=%.1f", SeedTemplates.canonical.count, totalRaw, totalCompact, avgReductionPct))
    }

    func testParseBuildResultMergePatch() throws {
        var base = SeedTemplates.canonical[0]
        base.backgroundGradientTo = .plum
        base.customBgHex = "#112233"
        base.accessorySummary = AccessorySummarySpec(title: "Old Title", subtitle: "Keep Sub", sfSymbol: "star")

        // 1. specPatch updates style/title fields, ignores id change, nulls clear optionals, accessorySummary shallow-merges.
        let patchJSON = """
        {
          "specPatch": {
            "id": "should-be-ignored",
            "title": "Renamed Widget",
            "surfaceTheme": "obsidian",
            "fontDesign": "serif",
            "borderStyle": "glow",
            "backgroundPattern": "dots",
            "backgroundGradientTo": null,
            "customBgHex": null,
            "accessorySummary": {"title": "New Title"}
          }
        }
        """
        let patched = try WidgetJSONParser.parseBuildResult(patchJSON, baseSpec: base)
        XCTAssertEqual(patched.spec.id, base.id)
        XCTAssertEqual(patched.spec.title, "Renamed Widget")
        XCTAssertEqual(patched.spec.surfaceTheme, .obsidian)
        XCTAssertEqual(patched.spec.fontDesign, .serif)
        XCTAssertEqual(patched.spec.borderStyle, .glow)
        XCTAssertEqual(patched.spec.backgroundPattern, .dots)
        XCTAssertNil(patched.spec.backgroundGradientTo)
        XCTAssertNil(patched.spec.customBgHex)
        XCTAssertEqual(patched.spec.rootNode, base.rootNode)
        XCTAssertEqual(patched.spec.accessorySummary?.title, "New Title")
        XCTAssertEqual(patched.spec.accessorySummary?.subtitle, "Keep Sub")
        XCTAssertEqual(patched.spec.accessorySummary?.sfSymbol, "star")
        XCTAssertNil(patched.initialSnapshot)
        XCTAssertFalse(patched.isSnapshotPatch)

        // 2. snapshotPatch returns isSnapshotPatch == true.
        let snapPatchJSON = """
        {"snapshotPatch": {"numbers": {"goal": 12}}}
        """
        let snapPatched = try WidgetJSONParser.parseBuildResult(snapPatchJSON, baseSpec: base)
        XCTAssertEqual(snapPatched.spec, base)
        XCTAssertTrue(snapPatched.isSnapshotPatch)
        XCTAssertEqual(snapPatched.initialSnapshot?.numbers["goal"], 12)
        XCTAssertEqual(snapPatched.initialSnapshot?.widgetId, base.id)

        // 3. specPatch rejected when baseSpec is nil.
        XCTAssertThrowsError(try WidgetJSONParser.parseBuildResult(patchJSON, baseSpec: nil))

        // 4. Empty patch / empty object rejected.
        XCTAssertThrowsError(try WidgetJSONParser.parseBuildResult("{}", baseSpec: base))
        XCTAssertThrowsError(try WidgetJSONParser.parseBuildResult("{\"specPatch\":{}}", baseSpec: base))

        // 5. Full {"spec": ...} still works with baseSpec != nil and returns isSnapshotPatch == false.
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let fullData = try encoder.encode(WidgetBuildResult(spec: base, initialSnapshot: WidgetSnapshot(widgetId: base.id, numbers: ["cups": 3])))
        let fullResult = try WidgetJSONParser.parseBuildResult(String(decoding: fullData, as: UTF8.self), baseSpec: base)
        XCTAssertFalse(fullResult.isSnapshotPatch)
        XCTAssertEqual(fullResult.spec, base)
        XCTAssertEqual(fullResult.initialSnapshot?.numbers["cups"], 3)
    }

    func testSeedCatalogJSONValidatesCleanly() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile.deletingLastPathComponent().deletingLastPathComponent()
        let seedURL = repoRoot.appendingPathComponent("BackendProxy/scripts/templates_seed.json")
        guard FileManager.default.fileExists(atPath: seedURL.path) else {
            return
        }
        let data = try Data(contentsOf: seedURL)
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let rawRows = try XCTUnwrap(top["templates"] as? [[String: Any]])

        let decoded = TemplateCatalogService.decodeResponse(data)
        if decoded.count != rawRows.count {
            let validIds = Set(decoded.map(\.id))
            let invalid = rawRows.compactMap { $0["id"] as? String }.filter { !validIds.contains($0) }
            XCTFail("Invalid templates rejected by WidgetSpecValidator (\(invalid.count)): \(invalid)")
        }
        XCTAssertGreaterThanOrEqual(decoded.count, 120)
        XCTAssertEqual(Set(decoded.map(\.id)).count, decoded.count, "Duplicate IDs found")

        let expectedCategories = ["Aesthetic", "Habits", "Productivity", "Countdowns", "Finance", "Fun & Social"]
        let countsByCat = Dictionary(grouping: decoded, by: \.category).mapValues(\.count)
        for cat in expectedCategories {
            XCTAssertGreaterThanOrEqual(countsByCat[cat] ?? 0, 15, "Category \(cat) should have >= 15 templates")
        }

        let families = Set(decoded.map(\.showcaseFamily))
        XCTAssertTrue(families.contains(.small))
        XCTAssertTrue(families.contains(.medium))
        XCTAssertTrue(families.contains(.large))

        let enc = JSONEncoder()
        let dec = JSONDecoder()
        for tpl in decoded {
            let spec = try tpl.makeSpec(newId: "w-test-\(tpl.id)")
            let validated = try WidgetSpecValidator.validate(spec)
            let roundTripData = try enc.encode(validated)
            let roundTripped = try dec.decode(WidgetSpec.self, from: roundTripData)
            XCTAssertEqual(validated, roundTripped, "Seed template \(tpl.id) must round-trip cleanly")
        }
        print("SEED_CATALOG_OK count=\(decoded.count) categories=\(countsByCat)")
    }
}
