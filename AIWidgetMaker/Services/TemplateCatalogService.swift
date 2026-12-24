import Foundation
import SharedKit

/// Fetches the v2 template catalog from `https://api.aiwidgetmaker.app/v2/templates`,
/// caches on disk for fast startup, and falls back to the bundled 142-template v2 seed.
public enum TemplateCatalogService {
    private static let cacheFileName = "remote_templates_v2.json"
    private static let lastFetchedKey = "templates.v2.lastFetchedAt"

    private static var cacheURL: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent(cacheFileName)
    }

    public static var endpointURL: URL? {
        let base = HostedCreditsAIClient.configuredBaseURL ?? HostedCreditsAIClient.defaultBaseURL
        return URL(string: base + "/v2/templates")
    }

    public static func isCacheFresh(maxAge: TimeInterval = 300) -> Bool {
        guard let last = AppGroupStore.defaults.object(forKey: lastFetchedKey) as? Double else { return false }
        return Date().timeIntervalSince1970 - last < maxAge
    }

    public static func loadCachedOrBundled() -> [SeedTemplates.GalleryTemplate] {
        if let url = cacheURL, let data = try? Data(contentsOf: url) {
            let decoded = decodeResponse(data)
            if !decoded.isEmpty { return decoded }
        }
        return SeedTemplates.bundledV2Templates()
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

    private struct V2TemplatesEnvelope: Decodable {
        struct Row: Decodable {
            var id: String
            var title: String
            var category: String
            var description: String?
            var family: WidgetFamilySize?
            var spec: WidgetSpec
            var initialState: WidgetState?
        }
        var format: Int?
        var templates: [Row]
    }

    public static func decodeResponse(_ data: Data) -> [SeedTemplates.GalleryTemplate] {
        guard let decoded = try? JSONCoders.isoDecoder.decode(V2TemplatesEnvelope.self, from: data) else {
            return []
        }
        return decoded.templates.compactMap { row in
            guard row.spec.format == 2 else { return nil }
            var spec = row.spec
            spec.id = row.id
            let st = row.initialState ?? WidgetRuntime.initialState(for: spec, widgetId: row.id)
            return SeedTemplates.GalleryTemplate(
                id: row.id,
                title: row.title,
                category: row.category,
                subtitle: row.description ?? "",
                family: row.family ?? spec.family,
                spec: spec,
                initialState: st
            )
        }
    }
}
