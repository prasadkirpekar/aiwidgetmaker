import Foundation
import AppIntents
import WidgetKit

public struct ToggleChecklistItemIntent: AppIntent {
    public static var title: LocalizedStringResource = "Toggle Task"
    public static var description = IntentDescription("Check off a checklist task inside the widget.")

    @Parameter(title: "Widget ID") public var widgetId: String
    @Parameter(title: "Items Key") public var itemsKey: String
    @Parameter(title: "Item Index") public var itemIndex: Int

    public init() { widgetId = ""; itemsKey = "tasks"; itemIndex = 0 }
    public init(widgetId: String, itemsKey: String = "tasks", itemIndex: Int) {
        self.widgetId = widgetId; self.itemsKey = itemsKey; self.itemIndex = itemIndex
    }

    public func perform() async throws -> some IntentResult {
        _ = AppGroupStore.shared.applyWidgetAction(
            widgetId: widgetId,
            action: .toggleItem(key: itemsKey, index: itemIndex)
        )
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
