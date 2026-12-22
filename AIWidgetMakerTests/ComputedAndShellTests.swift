import XCTest
@testable import SharedKit

final class ComputedAndShellTests: XCTestCase {

    func testComputedArithmeticAndChaining() throws {
        let json = """
        {
          "schemaVersion": 1,
          "id": "w-water-live",
          "title": "Daily Hydration",
          "kind": "water",
          "surfaceTheme": "emerald",
          "computed": {
            "remaining": {
              "op": "max",
              "args": [0, { "$expr": { "op": "sub", "args": [{ "$bind": "goal" }, { "$bind": "ml" }] } }]
            },
            "pct": {
              "op": "round",
              "args": [{ "$expr": { "op": "mul", "args": [{ "$expr": { "op": "div", "args": [{ "$bind": "ml" }, { "$bind": "goal" }] } }, 100] } }, 0]
            },
            "statusText": {
              "op": "if",
              "args": [
                { "$bind": "remaining" },
                { "$expr": { "op": "concat", "args": [{ "$bind": "remaining" }, " ml left"] } },
                "Goal reached!"
              ]
            },
            "safeDivZero": { "op": "div", "args": [10, 0] },
            "doneCount": { "op": "countWhere", "args": [{ "$bind": "tasks" }, true] },
            "totalTasks": { "op": "length", "args": [{ "$bind": "tasks" }] },
            "label": { "op": "coalesce", "args": [{ "$bind": "missingKey" }, "Fallback"] }
          },
          "layout": "splitRing",
          "slots": {
            "header": { "type": "text", "content": "HYDRATION", "style": "kicker" },
            "primary": { "type": "text", "content": "{statusText}", "style": "headline" },
            "secondary": { "type": "progressRing", "valueBindKey": "ml", "goalBindKey": "goal", "color": "mint" },
            "actions": { "type": "quickAddRow", "counterKey": "ml", "amounts": [250, 500], "unitLabel": "ml", "maxValue": 4000, "color": "mint" }
          }
        }
        """

        let spec = try WidgetSpecMigrator.decode(Data(json.utf8))
        let validated = try WidgetSpecValidator.validate(spec)
        XCTAssertEqual(validated.layout, .splitRing)
        XCTAssertFalse(validated.slots?.isEmpty ?? true)

        var snap = WidgetSnapshot(widgetId: "w-water-live")
        snap.numbers["ml"] = 1250
        snap.numbers["goal"] = 2000
        snap.checklists["tasks"] = [
            ChecklistEntry(label: "Morning", done: true),
            ChecklistEntry(label: "Noon", done: true),
            ChecklistEntry(label: "Evening", done: false),
        ]

        let resolved1 = validated.resolvedSnapshot(from: snap)
        XCTAssertEqual(resolved1.numbers["remaining"], 750)
        XCTAssertEqual(resolved1.numbers["pct"], 63)
        XCTAssertEqual(resolved1.strings["statusText"], "750 ml left")
        XCTAssertEqual(resolved1.numbers["safeDivZero"], 0)
        XCTAssertEqual(resolved1.numbers["doneCount"], 2)
        XCTAssertEqual(resolved1.numbers["totalTasks"], 3)
        XCTAssertEqual(resolved1.strings["label"], "Fallback")
        // Original snapshot must remain untouched.
        XCTAssertNil(snap.numbers["remaining"])

        // Hit goal -> derived values flip automatically.
        snap.numbers["ml"] = 2000
        let resolved2 = validated.resolvedSnapshot(from: snap)
        XCTAssertEqual(resolved2.numbers["remaining"], 0)
        XCTAssertEqual(resolved2.numbers["pct"], 100)
        XCTAssertEqual(resolved2.strings["statusText"], "Goal reached!")
    }

    func testComputedRejectsCyclesAndBadKeys() throws {
        let cycleSpec = WidgetSpec(
            id: "w-cyc", title: "Cycle", kind: .custom, surfaceTheme: .cobalt,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            computed: [
                "a": WidgetComputedExpression(op: .add, args: [.bind("b"), .number(1)]),
                "b": WidgetComputedExpression(op: .add, args: [.bind("a"), .number(1)]),
            ],
            rootNode: .text(content: "Hi", style: .body, maxLines: nil, bindKey: nil, color: nil)
        )
        XCTAssertThrowsError(try WidgetSpecValidator.validate(cycleSpec))

        let badKeySpec = WidgetSpec(
            id: "w-badkey", title: "BadKey", kind: .custom, surfaceTheme: .cobalt,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            computed: ["123bad": WidgetComputedExpression(op: .add, args: [.number(1), .number(2)])],
            rootNode: .text(content: "Hi", style: .body, maxLines: nil, bindKey: nil, color: nil)
        )
        XCTAssertThrowsError(try WidgetSpecValidator.validate(badKeySpec))
    }

    func testShellOnlyRequiresNonCustomLayoutAndNonEmptySlots() throws {
        let missingRootCustom = """
        {
          "schemaVersion": 1,
          "title": "Bad Custom",
          "layout": "custom",
          "slots": { "header": { "type": "text", "content": "Hi", "style": "body" } }
        }
        """
        XCTAssertThrowsError(try WidgetSpecMigrator.decode(Data(missingRootCustom.utf8)))

        let insecureSlotAction = WidgetSpec(
            id: "w-sec", title: "Insecure Slot", kind: .custom, surfaceTheme: .cobalt,
            refreshPolicy: WidgetRefreshPolicy(mode: .local, cadence: .manualTap),
            allowedDomains: ["example.com"],
            layout: .heroMetric,
            slots: WidgetLayoutSlots(
                actions: .actionButton(label: "Go", style: .primary, color: nil, action: .openURL(urlTemplate: "http://example.com", domainHost: "example.com"))
            ),
            rootNode: .text(content: "Fallback", style: .body, maxLines: nil, bindKey: nil, color: nil)
        )
        XCTAssertThrowsError(try WidgetSpecValidator.validate(insecureSlotAction))
    }
}
