import Foundation
import AppIntents
import WidgetKit

// LLD §7.3.1/7.3.2 — Interactive counter + undo intents (0 credits, snapshot JSON only).
public struct IncrementCounterIntent: AppIntent {
    public static var title: LocalizedStringResource = "Add to Counter"
    public static var description = IntentDescription("Increment a widget counter instantly from the Home Screen.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Counter Key") public var counterKey: String
    @Parameter(title: "Step") public var step: Double
    @Parameter(title: "Min Value") public var minValue: Double?
    @Parameter(title: "Max Value") public var maxValue: Double?
    @Parameter(title: "Wrap To Zero") public var wrapToZero: Bool

    public init() { widgetId = ""; counterKey = ""; step = 1; minValue = nil; maxValue = nil; wrapToZero = false }
    public init(widgetId: String, counterKey: String, step: Double = 1, minValue: Double? = nil, maxValue: Double? = nil, wrapToZero: Bool = false) {
        self.widgetId = widgetId; self.counterKey = counterKey; self.step = step; self.minValue = minValue; self.maxValue = maxValue; self.wrapToZero = wrapToZero
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
            SnapshotMutator.increment(&snap, counterKey: counterKey, step: step, minValue: minValue, maxValue: maxValue, wrapToZero: wrapToZero)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

public struct UndoCounterIntent: AppIntent {
    public static var title: LocalizedStringResource = "Undo"
    public static var description = IntentDescription("Undo the last counter tap.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "History Key") public var historyKey: String

    public init() { widgetId = ""; historyKey = "undoStack" }
    public init(widgetId: String, historyKey: String = "undoStack") {
        self.widgetId = widgetId; self.historyKey = historyKey
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.mutateSnapshot(widgetId: widgetId) { snap in
            SnapshotMutator.undo(&snap)
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
