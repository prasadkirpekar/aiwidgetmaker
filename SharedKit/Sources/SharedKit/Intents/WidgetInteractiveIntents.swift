import Foundation
import AppIntents
import WidgetKit

public struct ToggleFlagIntent: AppIntent {
    public static var title: LocalizedStringResource = "Toggle Switch"
    public static var description = IntentDescription("Toggle a boolean flag inside the widget.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Flag Key") public var flagKey: String

    public init() { widgetId = ""; flagKey = "flag" }
    public init(widgetId: String, flagKey: String) {
        self.widgetId = widgetId
        self.flagKey = flagKey
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
            SnapshotMutator.toggleFlag(&snap, flagKey: flagKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct CycleStateIntent: AppIntent {
    public static var title: LocalizedStringResource = "Cycle State"
    public static var description = IntentDescription("Cycle a widget state between options.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "State Key") public var stateKey: String
    @Parameter(title: "Options") public var options: [String]

    public init() { widgetId = ""; stateKey = "state"; options = [] }
    public init(widgetId: String, stateKey: String, options: [String]) {
        self.widgetId = widgetId
        self.stateKey = stateKey
        self.options = options
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
            SnapshotMutator.cycleState(&snap, stateKey: stateKey, options: options)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct SetStateIntent: AppIntent {
    public static var title: LocalizedStringResource = "Select Option"
    public static var description = IntentDescription("Set a widget state option directly from the Home Screen.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "State Key") public var stateKey: String
    @Parameter(title: "Value") public var value: String

    public init() { widgetId = ""; stateKey = "state"; value = "" }
    public init(widgetId: String, stateKey: String, value: String) {
        self.widgetId = widgetId
        self.stateKey = stateKey
        self.value = value
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
            SnapshotMutator.setState(&snap, stateKey: stateKey, value: value)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct RefreshWidgetDataIntent: AppIntent {
    public static var title: LocalizedStringResource = "Refresh Widget"
    public static var description = IntentDescription("Fetch fresh data from bound sources immediately.")

    @Parameter(title: "Widget ID") public var widgetId: String

    public init() { widgetId = "" }
    public init(widgetId: String) { self.widgetId = widgetId }

    public func perform() async throws -> some IntentResult {
        if let spec = AppGroupStore.shared.loadSpec(widgetId: widgetId) {
            let current = AppGroupStore.shared.loadSnapshot(widgetId: widgetId) ?? WidgetSnapshot(widgetId: spec.id)
            let refreshed = await WidgetDataRefresher().refresh(spec: spec, snapshot: current, isWidgetExtension: true)
            if refreshed.snapshot != current {
                AppGroupStore.shared.saveSnapshot(refreshed.snapshot)
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
