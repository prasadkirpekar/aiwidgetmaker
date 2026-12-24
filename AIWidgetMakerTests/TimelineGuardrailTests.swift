import XCTest
@testable import SharedKit

final class TimelineGuardrailTests: XCTestCase {
    func testSevenDaysInactivePauses() {
        var spec = SeedTemplates.canonical[0]
        spec.sources = [WidgetSourceDecl(id: "cal", kind: "calendar", refresh: .hourly)]
        let now = Date()
        let decision = TimelineGuardrail.decide(
            spec: spec,
            now: now,
            lastAppOpenDate: now.addingTimeInterval(-8 * 86400),
            pauseAfter7DaysInactive: true
        )
        XCTAssertEqual(decision, .pausedAfter7DaysInactive)
    }

    func testManualWhenNoLiveSources() {
        var spec = SeedTemplates.canonical[0]
        spec.sources = []
        let now = Date()
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec, now: now, lastAppOpenDate: now), .manualTap)
    }

    func testFetchLocalWhenLiveSourcesPresent() {
        var spec = SeedTemplates.canonical[0]
        spec.sources = [WidgetSourceDecl(id: "cal", kind: "calendar", refresh: .fifteenMin)]
        let now = Date()
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec, now: now, lastAppOpenDate: now), .fetchLocal)
    }

    func testHealthLockedDecision() {
        var spec = SeedTemplates.canonical[0]
        spec.sources = [WidgetSourceDecl(id: "hk", kind: "health", refresh: .thirtyMin)]
        let now = Date()
        XCTAssertEqual(
            TimelineGuardrail.decide(spec: spec, now: now, lastAppOpenDate: now, healthLocked: true),
            .healthLocked
        )
    }
}
