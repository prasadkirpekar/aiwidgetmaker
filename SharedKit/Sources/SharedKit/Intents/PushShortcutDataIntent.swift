import Foundation
import AppIntents
import WidgetKit

/// Lets Apple Shortcuts push custom JSON payloads straight into AI Widget Maker
/// so Home Screen widgets can bind to any Shortcut output locally on device.
public struct PushWidgetSourceDataIntent: AppIntent {
    public static var title: LocalizedStringResource = "Send Data to AI Widget Maker"
    public static var description = IntentDescription(
        "Save JSON data from a Shortcut as a live local data source for your widgets."
    )

    @Parameter(title: "Source Name") public var sourceName: String
    @Parameter(title: "JSON Data") public var jsonText: String

    public init() {
        sourceName = "My Shortcut"
        jsonText = "{}"
    }

    public init(sourceName: String, jsonText: String) {
        self.sourceName = sourceName
        self.jsonText = jsonText
    }

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmedName = sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = trimmedName.isEmpty ? "My Shortcut" : String(trimmedName.prefix(48))
        guard let data = jsonText.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) != nil else {
            return .result(dialog: "Couldn't save data — please pass valid JSON text.")
        }

        let sourceId = WidgetDataRefresher.capabilityId(for: "sc_" + displayName.lowercased())
        let inferred = DataSourceFieldInferrer.inferLocally(
            kind: .shortcut,
            data: data,
            rssFeed: nil,
            tools: [],
            readOnly: true
        )

        let store = AppGroupStore.shared
        store.saveShortcutPayload(sourceId: sourceId, data: data)

        var sources = store.loadSources()
        let config = SharedDataSourceConfig(
            id: sourceId,
            kind: .shortcut,
            name: displayName,
            url: "",
            authHeader: "",
            readOnly: true,
            enabled: true,
            tools: [],
            sampleResponse: inferred.compactSample,
            sampleSchema: inferred.fields.map { "\($0.name) (\($0.type.rawValue))" },
            sampleCapturedAt: Date(),
            fields: inferred.fields,
            writes: []
        )
        if let idx = sources.firstIndex(where: { $0.id == sourceId }) {
            sources[idx] = config
        } else {
            sources.append(config)
        }
        store.saveSources(sources)
        WidgetCenter.shared.reloadAllTimelines()

        return .result(dialog: "Updated \"\(displayName)\" with \(inferred.fields.count) fields.")
    }
}
