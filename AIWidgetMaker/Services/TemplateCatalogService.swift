import Foundation
import SharedKit

/// Fetches the remote template catalog from `https://api.aiwidgetmaker.app/v1/templates`,
/// caches validated payloads on disk for instant offline startup, and validates every row
/// through `WidgetSpecValidator` before exposing it to the Gallery.
public enum TemplateCatalogService {
    private static let cacheFileName = "remote_templates_v1.json"
    private static let lastFetchedKey = "templates.lastFetchedAt"

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(cacheFileName)
    }

    public static var endpointURL: URL? {
        let base = HostedCreditsAIClient.configuredBaseURL ?? HostedCreditsAIClient.defaultBaseURL
        return URL(string: base + "/v1/templates")
    }

    public static func isCacheFresh(maxAge: TimeInterval = 300) -> Bool {
        guard let last = AppGroupStore.defaults.object(forKey: lastFetchedKey) as? Double else { return false }
        return Date().timeIntervalSince1970 - last < maxAge
    }

    public static func loadCached() -> [SeedTemplates.GalleryTemplate]? {
        guard let url = cacheURL, let data = try? Data(contentsOf: url) else { return nil }
        let decoded = decodeResponse(data)
        return decoded.isEmpty ? nil : decoded
    }

    public static func fetchRemote(session: URLSession = .shared) async throws -> [SeedTemplates.GalleryTemplate] {
        guard let url = endpointURL else { throw AIServiceError.proxyNotConfigured }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await session.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw AIServiceError.httpStatus(status)
        }
        let templates = decodeResponse(data)
        if !templates.isEmpty {
            if let cacheURL {
                try? data.write(to: cacheURL, options: .atomic)
            }
            AppGroupStore.defaults.set(Date().timeIntervalSince1970, forKey: lastFetchedKey)
        }
        return templates
    }

    /// Decodes `{"templates": [...]}` and validates every spec through `WidgetSpecValidator`.
    /// Supports both envelope `{"spec": ..., "initialSnapshot": ..., "showcaseFamily": ...}`
    /// and bare `<WidgetSpec>` JSON inside each row's `spec` field.
    public static func decodeResponse(_ data: Data) -> [SeedTemplates.GalleryTemplate] {
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let rows = top["templates"] as? [[String: Any]] else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let encoder = JSONEncoder()
        encoder.outputFormatting = []

        var result: [SeedTemplates.GalleryTemplate] = []
        result.reserveCapacity(rows.count)

        for row in rows {
            guard let id = row["id"] as? String, !id.isEmpty,
                  let title = row["title"] as? String, !title.isEmpty,
                  let category = row["category"] as? String, !category.isEmpty,
                  let specObj = row["spec"] as? [String: Any] else {
                continue
            }
            let description = (row["description"] as? String) ?? ""

            let specDict: [String: Any]
            let snapDict: [String: Any]?
            let explicitFamilyRaw: String?
            let sourceLabel: String

            if let innerSpec = specObj["spec"] as? [String: Any] {
                specDict = innerSpec
                snapDict = specObj["initialSnapshot"] as? [String: Any]
                explicitFamilyRaw = specObj["showcaseFamily"] as? String
                sourceLabel = (specObj["sourceLabel"] as? String) ?? "Local"
            } else {
                specDict = specObj
                snapDict = nil
                explicitFamilyRaw = nil
                sourceLabel = "Local"
            }

            guard let specData = try? JSONSerialization.data(withJSONObject: specDict),
                  let decodedSpec = try? WidgetSpecMigrator.decode(specData, using: decoder) else {
                continue
            }

            var spec = decodedSpec
            spec.id = id
            let showcaseFamily = explicitFamilyRaw.flatMap(WidgetFamilySize.init(rawValue:))
                ?? spec.preferredFamily
                ?? .medium
            spec.preferredFamily = showcaseFamily

            guard let validSpec = try? WidgetSpecValidator.validate(spec),
                  let validSpecData = try? encoder.encode(validSpec),
                  let validSpecJSON = String(data: validSpecData, encoding: .utf8) else {
                continue
            }

            var snapshot: WidgetSnapshot
            if let snapDict,
               let snapData = try? JSONSerialization.data(withJSONObject: snapDict),
               let decodedSnap = try? decoder.decode(WidgetSnapshot.self, from: snapData) {
                snapshot = decodedSnap
            } else {
                snapshot = WidgetSnapshot(widgetId: id)
            }
            snapshot.widgetId = id
            SnapshotMutator.refreshDerivedLabels(&snapshot)

            result.append(SeedTemplates.GalleryTemplate(
                id: id,
                title: title,
                category: category,
                subtitle: description,
                sourceLabel: sourceLabel,
                costLabel: "",
                isLocal: true,
                previewKind: validSpec.kind,
                showcaseFamily: showcaseFamily,
                specJSON: validSpecJSON,
                snapshot: snapshot
            ))
        }
        return result
    }
}
