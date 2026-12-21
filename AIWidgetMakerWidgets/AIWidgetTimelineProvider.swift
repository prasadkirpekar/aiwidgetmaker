import WidgetKit
import SwiftUI
import SharedKit

// LLD §7.2 — Timeline guardrails in strict order. The extension reads ONLY
// App Group JSON snapshots (<30MB RAM, <8s network, no SwiftData, no SSE).
struct AIWidgetTimelineProvider: AppIntentTimelineProvider {
    init() {}

    func placeholder(in context: Context) -> AIWidgetEntry {
        AIWidgetEntry(date: Date(), configuration: nil, spec: nil, snapshot: nil, isPreview: true)
    }

    func snapshot(for configuration: WidgetConfigIntent, in context: Context) async -> AIWidgetEntry {
        guard let entity = configuration.widget else {
            return AIWidgetEntry(date: Date(), configuration: nil, spec: nil, snapshot: nil, isPreview: context.isPreview)
        }
        let loaded = load(widgetId: entity.id)
        return AIWidgetEntry(date: Date(), configuration: entity, spec: loaded.spec, snapshot: loaded.snapshot, isPreview: context.isPreview)
    }

    func timeline(for configuration: WidgetConfigIntent, in context: Context) async -> Timeline<AIWidgetEntry> {
        guard let entity = configuration.widget else {
            let entry = AIWidgetEntry(date: Date(), configuration: nil, spec: nil, snapshot: nil, isPreview: false)
            return Timeline(entries: [entry], policy: .never)
        }
        let loaded = load(widgetId: entity.id)
        guard let spec = loaded.spec else {
            let entry = AIWidgetEntry(date: Date(), configuration: entity, spec: nil, snapshot: nil, isPreview: false)
            return Timeline(entries: [entry], policy: .never)
        }
        var snap = loaded.snapshot ?? WidgetSnapshot(widgetId: spec.id)
        let defaults = AppGroupStore.defaults
        let now = Date()
        let mode: AIMode = defaults.string(forKey: "aiMode").flatMap(AIMode.init(rawValue:)) ?? .credits
        let balance = defaults.integer(forKey: "credits.balance")
        let decision = TimelineGuardrail.decide(
            spec: spec, now: now,
            lastAppOpenDate: AppGroupStore.lastAppOpenDate(from: defaults),
            dailyUsed: DailyCallTracker.used(defaults: defaults),
            dailyCap: DailyCallTracker.cap(defaults: defaults),
            balance: balance, mode: mode,
            healthLocked: false)

        let policy: TimelineReloadPolicy
        switch decision {
        case .pausedAfter7DaysInactive:
            snap.lastError = "Paused after 7d inactive · Open app"
            policy = .never
        case .manualTap:
            policy = .never
        case .dailyCapReached:
            snap.lastError = "Daily cap reached · cached"
            policy = .after(now.addingTimeInterval(1800))
        case .insufficientCredits:
            snap.lastError = "0 credits · cached"
            policy = .after(now.addingTimeInterval(1800))
        case .healthLocked:
            policy = .after(now.addingTimeInterval(1800))
        case .fetchLocal:
            let refreshed = await WidgetDataRefresher().refresh(spec: spec, snapshot: snap, isWidgetExtension: true)
            snap = refreshed.snapshot
            policy = refreshed.healthLocked ? .after(now.addingTimeInterval(1800)) : reloadPolicy(spec: spec, now: now)
        case .aiRefresh:
            // AI summaries run in the main app (BYOK keys / hosted proxy);
            // the extension serves the cached snapshot and re-checks later.
            // This keeps the extension free of Keychain AI calls + long sockets.
            policy = reloadPolicy(spec: spec, now: now)
        }
        if snap != loaded.snapshot { AppGroupStore.shared.saveSnapshot(snap) }
        let entry = AIWidgetEntry(date: now, configuration: entity, spec: spec, snapshot: snap, isPreview: false)
        return Timeline(entries: [entry], policy: policy)
    }

    // MARK: - Reload policy

    private func reloadPolicy(spec: WidgetSpec, now: Date) -> TimelineReloadPolicy {
        switch spec.refreshPolicy.cadence {
        case .hourly: return .after(now.addingTimeInterval(3600))
        case .manualTap: return .never
        case .whenUnlocked: return .after(now.addingTimeInterval(1800))
        case .autoIOS:
            // Deterministic jitter 30–60 min by widget id (honest iOS budget, LLD §1).
            let h = abs(spec.id.hashValue % 1800)
            return .after(now.addingTimeInterval(1800 + TimeInterval(h)))
        }
    }

    // MARK: - Loading

    private func load(widgetId: String) -> (spec: WidgetSpec?, snapshot: WidgetSnapshot?) {
        guard !widgetId.isEmpty, let spec = AppGroupStore.shared.loadSpec(widgetId: widgetId) else {
            return (nil, nil)
        }
        return (spec, AppGroupStore.shared.loadSnapshot(widgetId: widgetId) ?? WidgetSnapshot(widgetId: spec.id))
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
