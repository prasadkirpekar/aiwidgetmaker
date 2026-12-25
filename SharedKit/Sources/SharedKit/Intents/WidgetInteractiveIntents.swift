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
        _ = AppGroupStore.shared.applyWidgetAction(widgetId: widgetId, action: .toggleFlag(key: flagKey))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct CycleStateIntent: AppIntent {
    public static var title: LocalizedStringResource = "Cycle State"
    public static var description = IntentDescription("Cycle a widget choice state between options.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "State Key") public var stateKey: String

    public init() { widgetId = ""; stateKey = "state" }
    public init(widgetId: String, stateKey: String) {
        self.widgetId = widgetId
        self.stateKey = stateKey
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.applyWidgetAction(widgetId: widgetId, action: .cycle(key: stateKey))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct SetStateIntent: AppIntent {
    public static var title: LocalizedStringResource = "Select Option"
    public static var description = IntentDescription("Set a widget choice option directly from the Home Screen.")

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
        _ = AppGroupStore.shared.applyWidgetAction(widgetId: widgetId, action: .set(key: stateKey, value: .string(value)))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct RunWidgetActionIntent: AppIntent {
    public static var title: LocalizedStringResource = "Run Widget Action"
    public static var description = IntentDescription("Run a widget state action (reset, batch, pushSeries, set, or tappable card action) directly from the Home Screen.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Action JSON") public var actionJSON: String

    public init() { widgetId = ""; actionJSON = "" }
    public init(widgetId: String, action: WidgetAction) {
        self.widgetId = widgetId
        if let data = try? JSONCoders.encoder.encode(action),
           let str = String(data: data, encoding: .utf8) {
            self.actionJSON = str
        } else {
            self.actionJSON = ""
        }
    }

    public func perform() async throws -> some IntentResult {
        if let data = actionJSON.data(using: .utf8),
           let action = try? JSONCoders.decoder.decode(WidgetAction.self, from: data) {
            _ = AppGroupStore.shared.applyWidgetAction(widgetId: widgetId, action: action)
            WidgetCenter.shared.reloadAllTimelines()
        }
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
            let current = AppGroupStore.shared.loadState(widgetId: widgetId) ?? WidgetRuntime.initialState(for: spec, widgetId: spec.id)
            let refreshed = await WidgetDataRefresher().refresh(spec: spec, state: current, isWidgetExtension: true)
            if refreshed.state != current {
                AppGroupStore.shared.saveState(refreshed.state)
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
