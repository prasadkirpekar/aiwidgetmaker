import Foundation
import AppIntents
import WidgetKit

// Interactive numeric increment + global undo intents (0 credits, typed v2 state only).
public struct IncrementCounterIntent: AppIntent {
    public static var title: LocalizedStringResource = "Add to Counter"
    public static var description = IntentDescription("Increment a widget counter instantly from the Home Screen.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "State Key") public var stateKey: String
    @Parameter(title: "Step") public var step: Double
    @Parameter(title: "Wrap") public var wrap: Bool

    public init() { widgetId = ""; stateKey = ""; step = 1; wrap = false }
    public init(widgetId: String, stateKey: String, step: Double = 1, wrap: Bool = false) {
        self.widgetId = widgetId; self.stateKey = stateKey; self.step = step; self.wrap = wrap
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.applyWidgetAction(
            widgetId: widgetId,
            action: .increment(key: stateKey, step: step, wrap: wrap ? true : nil)
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct UndoCounterIntent: AppIntent {
    public static var title: LocalizedStringResource = "Undo"
    public static var description = IntentDescription("Undo the last widget state change.")

    @Parameter(title: "Widget ID") public var widgetId: String

    public init() { widgetId = "" }
    public init(widgetId: String) {
        self.widgetId = widgetId
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.applyWidgetAction(widgetId: widgetId, action: .undo)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
