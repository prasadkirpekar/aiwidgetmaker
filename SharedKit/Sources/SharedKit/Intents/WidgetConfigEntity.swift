import Foundation
import AppIntents

// LLD §7.3.5 — Widget picker entity. suggestedEntities returns ONLY widgets
// with showInWidgetPicker == true, sourced from the App Group index JSON so the
// widget extension never opens SwiftData.
public struct WidgetConfigEntity: AppEntity {
    public static var typeDisplayRepresentation: TypeDisplayRepresentation = "Widget"
    public static var defaultQuery = WidgetConfigQuery()

    public var id: String
    public var title: String
    public var subtitle: String
    public var showInWidgetPicker: Bool

    public init(id: String, title: String, subtitle: String = "", showInWidgetPicker: Bool = true) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.showInWidgetPicker = showInWidgetPicker
    }

    public var displayRepresentation: DisplayRepresentation {
        subtitle.isEmpty
            ? DisplayRepresentation(title: "\(title)")
            : DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
    }
}

public struct WidgetConfigQuery: EntityStringQuery {
    public init() {}

    /// Resolves picker-visible entries from the App Group index.
    public static func resolvePickerEntries(from index: [WidgetIndexEntry]) -> [WidgetIndexEntry] {
        index.filter(\.showInWidgetPicker)
    }

    public static func resolveSearchEntities(matching query: String, from index: [WidgetIndexEntry]) -> [WidgetConfigEntity] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = resolvePickerEntries(from: index)
        let filtered = q.isEmpty ? entries : entries.filter {
            $0.title.localizedStandardContains(q) || $0.subtitle.localizedStandardContains(q)
        }
        return filtered.map { WidgetConfigEntity(id: $0.id, title: $0.title, subtitle: $0.subtitle, showInWidgetPicker: true) }
    }

    /// Resolves requested widget identifiers from the App Group index (including
    /// widgets hidden from the picker so already-placed widgets stay valid).
    public static func resolveEntities(for identifiers: [String], from index: [WidgetIndexEntry]) -> [WidgetConfigEntity] {
        let indexByID = Dictionary(uniqueKeysWithValues: index.map { ($0.id, $0) })
        return identifiers.compactMap { id in
            guard let entry = indexByID[id] else { return nil }
            return WidgetConfigEntity(id: entry.id, title: entry.title, subtitle: entry.subtitle, showInWidgetPicker: entry.showInWidgetPicker)
        }
    }

    public func entities(matching string: String) async throws -> [WidgetConfigEntity] {
        Self.resolveSearchEntities(matching: string, from: AppGroupStore.shared.loadIndex())
    }

    public func entities(for identifiers: [WidgetConfigEntity.ID]) async throws -> [WidgetConfigEntity] {
        Self.resolveEntities(for: identifiers, from: AppGroupStore.shared.loadIndex())
    }

    public func suggestedEntities() async throws -> [WidgetConfigEntity] {
        Self.resolvePickerEntries(from: AppGroupStore.shared.loadIndex())
            .map { WidgetConfigEntity(id: $0.id, title: $0.title, subtitle: $0.subtitle, showInWidgetPicker: true) }
    }

    public func defaultResult() async -> WidgetConfigEntity? {
        nil
    }
}

/// Configuration intent wrapping the picker entity (AppIntentConfiguration entry point).
/// The entity + query above drive the iOS widget picker; this intent is what the
/// timeline provider receives as `configuration`.
public struct WidgetConfigIntent: WidgetConfigurationIntent {
    public static var title: LocalizedStringResource = "AI Widget Maker Widget"
    public static var description = IntentDescription("Choose an AI-built widget to display.")

    @Parameter(title: "Widget") public var widget: WidgetConfigEntity?

    public init() {}
    public init(widget: WidgetConfigEntity?) { self.widget = widget }

    public func perform() async throws -> some IntentResult {
        .result()
    }
}

public struct SharedKitAppIntentsPackage: AppIntentsPackage {
    public static var includedPackages: [any AppIntentsPackage.Type] { [] }
    public init() {}
}
