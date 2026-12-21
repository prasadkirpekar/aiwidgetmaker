import XCTest
@testable import SharedKit

final class TimelineGuardrailTests: XCTestCase {
    private func spec(mode: RefreshMode, cadence: RefreshCadence, pause: Bool = true) -> WidgetSpec {
        var s = SeedTemplates.canonical[0]
        s.refreshPolicy = WidgetRefreshPolicy(mode: mode, cadence: cadence)
        s.pauseAfter7DaysInactive = pause
        return s
    }

    func testSevenDaysInactivePauses() {
        let now = Date()
        let decision = TimelineGuardrail.decide(spec: spec(mode: .aiSummary, cadence: .autoIOS),
                                                now: now, lastAppOpenDate: now.addingTimeInterval(-8 * 86400),
                                                dailyUsed: 0, dailyCap: 20, balance: 50, mode: .credits)
        XCTAssertEqual(decision, .pausedAfter7DaysInactive)
    }

    func testDailyCapSkipsAICall() {
        let now = Date()
        let decision = TimelineGuardrail.decide(spec: spec(mode: .aiSummary, cadence: .autoIOS),
                                                now: now, lastAppOpenDate: now,
                                                dailyUsed: 20, dailyCap: 20, balance: 50, mode: .credits)
        XCTAssertEqual(decision, .dailyCapReached)
    }

    func testManualTapAndLocalAndInsufficient() {
        let now = Date()
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec(mode: .local, cadence: .manualTap, pause: false),
                                                now: now, lastAppOpenDate: now, dailyUsed: 0, dailyCap: 20, balance: 0, mode: .credits),
                       .manualTap)
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec(mode: .local, cadence: .hourly, pause: false),
                                                now: now, lastAppOpenDate: now, dailyUsed: 0, dailyCap: 20, balance: 0, mode: .credits),
                       .fetchLocal)
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec(mode: .aiSummary, cadence: .autoIOS, pause: false),
                                                now: now, lastAppOpenDate: now, dailyUsed: 0, dailyCap: 20, balance: 0, mode: .credits),
                       .insufficientCredits)
        XCTAssertEqual(TimelineGuardrail.decide(spec: spec(mode: .aiSummary, cadence: .autoIOS, pause: false),
                                                now: now, lastAppOpenDate: now, dailyUsed: 0, dailyCap: 20, balance: 0, mode: .byok),
                       .aiRefresh)
    }

    func testHealthLockedDecision() {
        var s = SeedTemplates.canonical[0]
        s.dataSourceBindings = [WidgetDataBinding(sourceType: .healthKit)]
        s.refreshPolicy = WidgetRefreshPolicy(mode: .local, cadence: .whenUnlocked)
        s.pauseAfter7DaysInactive = false
        let now = Date()
        XCTAssertEqual(TimelineGuardrail.decide(spec: s, now: now, lastAppOpenDate: now,
                                                dailyUsed: 0, dailyCap: 20, balance: 0, mode: .credits, healthLocked: true),
                       .healthLocked)
    }
}
