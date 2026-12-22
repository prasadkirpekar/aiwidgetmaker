import XCTest
@testable import SharedKit

final class WidgetHeightBudgetTests: XCTestCase {
    func testStandardPhoneReferenceSizesMatchHeightTiers() {
        XCTAssertEqual(WidgetFamilySize.small.heightTier, .short)
        XCTAssertEqual(WidgetFamilySize.medium.heightTier, .short)
        XCTAssertEqual(WidgetFamilySize.large.heightTier, .tall)

        XCTAssertEqual(WidgetFamilySize.small.referenceSize.height, 158)
        XCTAssertEqual(WidgetFamilySize.medium.referenceSize.height, 158)
        XCTAssertEqual(WidgetFamilySize.large.referenceSize.height, 345)
    }

    func testAll142SeedTemplatesFitWithinStandardPhoneHeightBudget() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let seedURL = projectRoot.appendingPathComponent("BackendProxy/scripts/templates_seed.json")
        let data = try Data(contentsOf: seedURL)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = try XCTUnwrap(root?["templates"] as? [[String: Any]])
        XCTAssertGreaterThanOrEqual(rows.count, 140)

        let decoder = JSONDecoder()
        var overflows: [String] = []
        for row in rows {
            let id = row["id"] as? String ?? "unknown"
            let env = try XCTUnwrap(row["spec"] as? [String: Any])
            let specObj = try XCTUnwrap(env["spec"] as? [String: Any])
            let famRaw = env["showcaseFamily"] as? String ?? "medium"
            let fam = WidgetFamilySize(rawValue: famRaw) ?? .medium
            let specData = try JSONSerialization.data(withJSONObject: specObj)
            let spec = try decoder.decode(WidgetSpec.self, from: specData)

            let over = WidgetHeightBudget.overflow(for: spec, family: fam)
            if over > 4.0 {
                let est = Int(WidgetHeightBudget.estimatedContentHeight(of: spec, family: fam))
                let maxH = Int(WidgetHeightBudget.maxContentHeight(for: fam))
                overflows.append("\(id) (\(fam.rawValue): \(est)pt > \(maxH)pt)")
            }
        }
        XCTAssertTrue(overflows.isEmpty, "Templates exceeding standard iPhone height budget:\n\(overflows.joined(separator: "\n"))")
    }

    func testSprintCalendarFitsMediumAndLargeAfterHeightTierDegradation() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let seedURL = projectRoot.appendingPathComponent("BackendProxy/scripts/templates_seed.json")
        let data = try Data(contentsOf: seedURL)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = try XCTUnwrap(root?["templates"] as? [[String: Any]])
        let sprint = try XCTUnwrap(rows.first { ($0["id"] as? String) == "pro-sprint-cal" })
        let env = try XCTUnwrap(sprint["spec"] as? [String: Any])
        let specData = try JSONSerialization.data(withJSONObject: try XCTUnwrap(env["spec"]))
        let spec = try JSONDecoder().decode(WidgetSpec.self, from: specData)

        XCTAssertEqual(WidgetHeightBudget.overflow(for: spec, family: .small), 0, "Small should fit via weekStrip")
        XCTAssertEqual(WidgetHeightBudget.overflow(for: spec, family: .medium), 0, "Medium should fit via 2-week strip")
        XCTAssertEqual(WidgetHeightBudget.overflow(for: spec, family: .large), 0, "Large should fit full month grid")
    }

    func testAll142SeedTemplatesFitAcrossAllThreeFamilies() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let seedURL = projectRoot.appendingPathComponent("BackendProxy/scripts/templates_seed.json")
        let data = try Data(contentsOf: seedURL)
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let rows = try XCTUnwrap(root?["templates"] as? [[String: Any]])
        XCTAssertGreaterThanOrEqual(rows.count, 140)

        let decoder = JSONDecoder()
        var overflows: [String] = []
        for row in rows {
            let id = row["id"] as? String ?? "unknown"
            let env = try XCTUnwrap(row["spec"] as? [String: Any])
            let specObj = try XCTUnwrap(env["spec"] as? [String: Any])
            let specData = try JSONSerialization.data(withJSONObject: specObj)
            let spec = try decoder.decode(WidgetSpec.self, from: specData)

            for fam in [WidgetFamilySize.small, .medium, .large] {
                let over = WidgetHeightBudget.overflow(for: spec, family: fam)
                if over > 0 {
                    let est = Int(WidgetHeightBudget.estimatedContentHeight(of: spec, family: fam))
                    let maxH = Int(WidgetHeightBudget.maxContentHeight(for: fam))
                    overflows.append("\(id) (\(fam.rawValue): \(est)pt > \(maxH)pt, over=\(Int(over))pt)")
                }
            }
        }
        XCTAssertTrue(overflows.isEmpty, "Templates exceeding height budget across S/M/L:\n\(overflows.joined(separator: "\n"))")
    }
}
