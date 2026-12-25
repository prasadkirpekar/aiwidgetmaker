import WidgetKit
import SwiftUI
import SharedKit

// LLD §7.4 — Widgetsmith-style single configurable widget: shows a generic branded
// preview in the Add Widget gallery, and immediately prompts to pick any app widget
// upon placement (iOS 18+) or on tap in Lock Screen Customize mode / Edit Widget.
struct ConfigurableAIWidget: Widget {
    var body: some WidgetConfiguration {
        Self.baseConfiguration()
    }

    static func baseConfiguration() -> some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "ConfigurableAIWidget",
            intent: WidgetConfigIntent.self,
            provider: AIWidgetTimelineProvider()
        ) { entry in
            AIWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("AI Widget Maker")
        .description("Add to your Home Screen or Lock Screen, then choose any widget you built in AI Widget Maker.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@available(iOS 18.0, *)
struct ConfigurableAIWidgetPrompting: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "ConfigurableAIWidget",
            intent: WidgetConfigIntent.self,
            provider: AIWidgetTimelineProvider()
        ) { entry in
            AIWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("AI Widget Maker")
        .description("Add to your Home Screen or Lock Screen, then choose any widget you built in AI Widget Maker.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
        .promptsForUserConfiguration()
    }
}
