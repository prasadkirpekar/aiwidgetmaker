import Foundation
import SharedKit

/// Reports the device's real platform capabilities & source permissions to `/v1/generate`.
/// Never sends private data values, URLs, or credentials — only availability status,
/// custom source IDs, field names/types, and allowed write tool names.
public enum CapabilityReporter {
    public static func current(
        nativeSources: [NativeSource],
        remoteEndpoints: [RemoteEndpoint],
        excludedSourceIds: Set<String>
    ) -> WidgetCapabilities {
        var sources: [String: String] = [:]

        let calIncluded = !excludedSourceIds.contains("ns-cal")
        sources["calendar"] = calIncluded ? EventKitSnapshotReader.calendarStatus : "unavailable"
        sources["reminders"] = calIncluded ? EventKitSnapshotReader.remindersStatus : "unavailable"

        if FeatureFlags.healthKit, !excludedSourceIds.contains("ns-health"),
           let healthToggle = nativeSources.first(where: { $0.id == "ns-health" }) {
            if !HealthKitSnapshotReader.isAvailable {
                sources["health"] = "unavailable"
            } else if healthToggle.enabled {
                sources["health"] = "granted"
            } else {
                sources["health"] = "notDetermined"
            }
        } else {
            sources["health"] = "unavailable"
        }

        if FeatureFlags.serverWeather && !excludedSourceIds.contains("ns-weather") &&
            (nativeSources.first(where: { $0.id == "ns-weather" })?.enabled ?? true) {
            sources["weather"] = "available"
        } else if FeatureFlags.locationWeather, !excludedSourceIds.contains("ns-weather"),
                  nativeSources.first(where: { $0.id == "ns-weather" })?.enabled == true {
            sources["weather"] = LocationReader.storedRoundedCoordinate != nil ? "available" : "notDetermined"
        } else {
            sources["weather"] = "unavailable"
        }

        var custom: [CustomSourceCapability] = []
        if FeatureFlags.remoteDataSourcesAndMCP {
            for ep in remoteEndpoints where ep.enabled && !excludedSourceIds.contains(ep.id) {
                let kindStr: String
                switch ep.kind {
                case .restAPI: kindStr = "rest"
                case .rss: kindStr = "rss"
                case .remoteMCP: kindStr = "mcp"
                case .shortcut: kindStr = "shortcut"
                }
                let fields: [SourceManifestField]
                if !ep.fields.isEmpty {
                    fields = ep.fields
                        .filter(\.enabled)
                        .prefix(16)
                        .map { SourceManifestField(name: CustomSourceFieldMapping.sanitizeKeyName($0.name), type: $0.type) }
                } else {
                    fields = parseFields(from: ep)
                }
                let allowedWrites: [SourceManifestWrite]? = (ep.readOnly || ep.writes.isEmpty) ? nil : ep.writes
                custom.append(CustomSourceCapability(
                    id: WidgetDataRefresher.capabilityId(for: ep.id),
                    kind: kindStr,
                    name: ep.name.isEmpty ? ep.kind.rawValue : ep.name,
                    fields: fields,
                    writes: allowedWrites
                ))
            }
        }

        return WidgetCapabilities(platform: "ios", sources: sources, custom: custom)
    }

    private static func parseFields(from ep: RemoteEndpoint) -> [SourceManifestField] {
        var result: [SourceManifestField] = []
        var seen = Set<String>()
        for raw in ep.sampleSchema.prefix(16) {
            let parts = raw.split(separator: "(", maxSplits: 1)
            let namePart = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !namePart.isEmpty else { continue }
            let sanitized = CustomSourceFieldMapping.sanitizeKeyName(namePart, fallbackIndex: result.count + 1)
            guard seen.insert(sanitized).inserted else { continue }
            let typeHint = parts.count > 1 ? parts[1].lowercased() : ""
            let stateType: WidgetStateType
            if typeHint.contains("series") || typeHint.contains("numberarray") {
                stateType = .series
            } else if typeHint.contains("list") || typeHint.contains("stringarray") {
                stateType = .list
            } else if typeHint.contains("number") {
                stateType = .number
            } else if typeHint.contains("flag") || typeHint.contains("bool") {
                stateType = .flag
            } else {
                stateType = .text
            }
            result.append(SourceManifestField(name: sanitized, type: stateType))
        }
        return result
    }
}
