import WidgetKit
import SwiftUI
import SharedKit

struct AIWidgetTimelineProvider: AppIntentTimelineProvider {
    init() {}

    func placeholder(in context: Context) -> AIWidgetEntry {
        AIWidgetEntry(date: Date(), configuration: nil, spec: nil, state: nil, isPreview: true)
    }

    func snapshot(for configuration: WidgetConfigIntent, in context: Context) async -> AIWidgetEntry {
        guard let entity = configuration.widget else {
            return AIWidgetEntry(date: Date(), configuration: nil, spec: nil, state: nil, isPreview: context.isPreview)
        }
        let loaded = load(widgetId: entity.id)
        return AIWidgetEntry(
            date: Date(),
            configuration: entity,
            spec: loaded.spec,
            state: loaded.state,
            legacyTitle: loaded.legacyTitle,
            isPreview: context.isPreview
        )
    }

    func timeline(for configuration: WidgetConfigIntent, in context: Context) async -> Timeline<AIWidgetEntry> {
        guard let entity = configuration.widget else {
            let entry = AIWidgetEntry(date: Date(), configuration: nil, spec: nil, state: nil, isPreview: false)
            return Timeline(entries: [entry], policy: .never)
        }
        let loaded = load(widgetId: entity.id)
        guard let spec = loaded.spec else {
            let entry = AIWidgetEntry(
                date: Date(),
                configuration: entity,
                spec: nil,
                state: nil,
                legacyTitle: loaded.legacyTitle,
                isPreview: false
            )
            return Timeline(entries: [entry], policy: .never)
        }
        var st = loaded.state ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)
        let now = Date()
        let decision = TimelineGuardrail.decide(
            spec: spec,
            now: now,
            lastAppOpenDate: AppGroupStore.lastAppOpenDate(),
            pauseAfter7DaysInactive: AppGroupStore.pauseAfter7DaysInactive,
            healthLocked: false
        )

        let policy: TimelineReloadPolicy
        switch decision {
        case .pausedAfter7DaysInactive:
            st.lastError = "Paused after 7d inactive · Open app"
            policy = .never
        case .manualTap:
            if spec.needsMidnightRollover, let nextMidnight = Self.nextLocalMidnight(after: now) {
                policy = .after(nextMidnight)
            } else {
                policy = .never
            }
        case .healthLocked:
            policy = .after(now.addingTimeInterval(1800))
        case .fetchLocal:
            let refreshed = await WidgetDataRefresher().refresh(spec: spec, state: st, isWidgetExtension: true)
            st = refreshed.state
            policy = refreshed.healthLocked ? .after(now.addingTimeInterval(1800)) : reloadPolicy(spec: spec, now: now)
        }
        if st != loaded.state {
            AppGroupStore.shared.saveState(st)
        }
        let entry = AIWidgetEntry(date: now, configuration: entity, spec: spec, state: st, isPreview: false)
        return Timeline(entries: [entry], policy: policy)
    }

    private func reloadPolicy(spec: WidgetSpec, now: Date) -> TimelineReloadPolicy {
        let baseDate: Date? = {
            switch spec.primaryCadence {
            case .fifteenMin: return now.addingTimeInterval(900)
            case .thirtyMin: return now.addingTimeInterval(1800)
            case .hourly: return now.addingTimeInterval(3600)
            case .daily: return now.addingTimeInterval(86_400)
            case .manual: return nil
            }
        }()
        let midnightDate = spec.needsMidnightRollover ? Self.nextLocalMidnight(after: now) : nil
        switch (baseDate, midnightDate) {
        case (let a?, let b?): return .after(min(a, b))
        case (let a?, nil): return .after(a)
        case (nil, let b?): return .after(b)
        case (nil, nil): return .never
        }
    }

    static func nextLocalMidnight(after now: Date, calendar: Calendar = .current) -> Date? {
        let startOfToday = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: 1, to: startOfToday)
    }

    private func load(widgetId: String) -> (spec: WidgetSpec?, state: WidgetState?, legacyTitle: String?) {
        guard !widgetId.isEmpty else { return (nil, nil, nil) }
        if let spec = AppGroupStore.shared.loadSpec(widgetId: widgetId) {
            let st = AppGroupStore.shared.loadState(widgetId: widgetId) ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)
            return (spec, st, nil)
        }
        if let legacy = AppGroupStore.shared.loadLegacySpec(widgetId: widgetId) {
            return (nil, nil, legacy.title)
        }
        return (nil, nil, nil)
    }

    func recommendations() -> [AppIntentRecommendation<WidgetConfigIntent>] {
        AppGroupStore.shared.loadIndex()
            .filter(\.showInWidgetPicker)
            .map { entry in
                let entity = WidgetConfigEntity(id: entry.id, title: entry.title, subtitle: entry.subtitle, showInWidgetPicker: true)
                return AppIntentRecommendation(intent: WidgetConfigIntent(widget: entity), description: entry.title)
            }
    }
}
