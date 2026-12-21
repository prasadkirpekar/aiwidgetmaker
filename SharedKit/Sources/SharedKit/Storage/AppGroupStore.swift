import Foundation
import CryptoKit

// LLD §5.1/§5.3 — App Group JSON snapshots (<2ms, ~1KB) for WidgetKit/AppIntents.
// Falls back to the documents directory when the App Group entitlement is absent
// (unsigned Simulator builds) so the app + extension share files in-process there too.
public struct WidgetIndexEntry: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var subtitle: String
    public var showInWidgetPicker: Bool

    private enum CodingKeys: String, CodingKey {
        case id, title, subtitle, showInWidgetPicker
    }

    public init(id: String, title: String, subtitle: String = "", showInWidgetPicker: Bool) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.showInWidgetPicker = showInWidgetPicker
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        showInWidgetPicker = try c.decodeIfPresent(Bool.self, forKey: .showInWidgetPicker) ?? true
    }
}

public final class AppGroupStore: @unchecked Sendable {
    public static let groupID = "group.app.aiwidgetmaker.shared"
    public static let shared = AppGroupStore()

    public let baseURL: URL
    public let isUsingAppGroupContainer: Bool
    private let queue = DispatchQueue(label: "app.aiwidgetmaker.appgroupstore")

    public init(baseURL: URL? = nil) {
        if let baseURL {
            self.baseURL = baseURL
            self.isUsingAppGroupContainer = true
        } else if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.groupID) {
            self.baseURL = group
            self.isUsingAppGroupContainer = true
        } else {
            self.baseURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("AIWidgetMakerShared", isDirectory: true)
            self.isUsingAppGroupContainer = false
        }
        try? FileManager.default.createDirectory(at: snapshotsDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: imagesDir, withIntermediateDirectories: true)
    }

    public var snapshotsDir: URL { baseURL.appendingPathComponent("snapshots", isDirectory: true) }
    public var imagesDir: URL { baseURL.appendingPathComponent("images", isDirectory: true) }
    public var indexURL: URL { baseURL.appendingPathComponent("widgets-index.json") }
    public var sourcesIndexURL: URL { baseURL.appendingPathComponent("sources-index.json") }
    public func snapshotURL(widgetId: String) -> URL { snapshotsDir.appendingPathComponent("\(widgetId).json") }
    public func specURL(widgetId: String) -> URL { snapshotsDir.appendingPathComponent("\(widgetId)-spec.json") }
    public func imageURL(forKey key: String) -> URL { imagesDir.appendingPathComponent("\(key).img") }

    public static func mediaCacheKey(for identifier: String) -> String {
        let digest = SHA256.hash(data: Data(identifier.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    private var encoder: JSONEncoder { JSONCoders.sortedISOEncoder }
    private var decoder: JSONDecoder { JSONCoders.isoDecoder }

    public func saveSnapshot(_ snapshot: WidgetSnapshot) {
        queue.sync { writeAtomic(try? encoder.encode(snapshot), to: snapshotURL(widgetId: snapshot.widgetId)) }
    }
    public func loadSnapshot(widgetId: String) -> WidgetSnapshot? {
        queue.sync { load(WidgetSnapshot.self, from: snapshotURL(widgetId: widgetId)) }
    }
    public func saveSpec(_ spec: WidgetSpec) {
        queue.sync { writeAtomic(try? encoder.encode(spec), to: specURL(widgetId: spec.id)) }
    }
    public func loadSpec(widgetId: String) -> WidgetSpec? {
        queue.sync { load(WidgetSpec.self, from: specURL(widgetId: widgetId)) }
    }
    public func deleteWidgetFiles(widgetId: String) {
        try? FileManager.default.removeItem(at: snapshotURL(widgetId: widgetId))
        try? FileManager.default.removeItem(at: specURL(widgetId: widgetId))
    }

    public func saveIndex(_ entries: [WidgetIndexEntry]) {
        queue.sync { writeAtomic(try? encoder.encode(entries), to: indexURL) }
    }
    public func loadIndex() -> [WidgetIndexEntry] {
        queue.sync { load([WidgetIndexEntry].self, from: indexURL) ?? [] }
    }

    public func saveSources(_ sources: [SharedDataSourceConfig]) {
        queue.sync { writeAtomic(try? encoder.encode(sources), to: sourcesIndexURL) }
    }
    public func loadSources() -> [SharedDataSourceConfig] {
        queue.sync { load([SharedDataSourceConfig].self, from: sourcesIndexURL) ?? [] }
    }

    public func saveImageData(_ data: Data, forKey key: String) {
        queue.sync {
            writeAtomic(data, to: imageURL(forKey: key))
            pruneImagesLocked(maxFiles: 60, keepNewest: 50)
        }
    }

    public func loadImageData(forKey key: String) -> Data? {
        queue.sync { try? Data(contentsOf: imageURL(forKey: key)) }
    }

    public func hasImageData(forKey key: String) -> Bool {
        queue.sync { FileManager.default.fileExists(atPath: imageURL(forKey: key).path) }
    }

    private func pruneImagesLocked(maxFiles: Int, keepNewest: Int) {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: imagesDir, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]),
              urls.count > maxFiles else { return }
        let sorted = urls.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast
            return da > db
        }
        for stale in sorted.dropFirst(keepNewest) {
            try? FileManager.default.removeItem(at: stale)
        }
    }

    /// Mutates a snapshot on disk under a serial queue (AppIntents run in extension process).
    @discardableResult
    public func mutateSnapshot(widgetId: String, _ mutate: (inout WidgetSnapshot) -> Void) -> WidgetSnapshot? {
        queue.sync { () -> WidgetSnapshot? in
            guard var snap = loadSnapshotLocked(widgetId: widgetId) else { return nil }
            mutate(&snap)
            snap.updatedAt = Date()
            if let data = try? encoder.encode(snap) { writeAtomic(data, to: snapshotURL(widgetId: widgetId)) }
            return snap
        }
    }

    private func loadSnapshotLocked(widgetId: String) -> WidgetSnapshot? { load(WidgetSnapshot.self, from: snapshotURL(widgetId: widgetId)) }

    private func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func writeAtomic(_ data: Data?, to url: URL) {
        guard let data else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic])
    }

    // MARK: - Shared UserDefaults (LLD §5.4)
    public static var defaults: UserDefaults {
        UserDefaults(suiteName: groupID) ?? .standard
    }
    public static func lastAppOpenDate(from defaults: UserDefaults = AppGroupStore.defaults) -> Date {
        let t = defaults.double(forKey: "lastAppOpenDate")
        return t > 0 ? Date(timeIntervalSince1970: t) : Date.distantPast
    }
    public static func touchLastAppOpen(_ date: Date = Date(), defaults: UserDefaults = AppGroupStore.defaults) {
        defaults.set(date.timeIntervalSince1970, forKey: "lastAppOpenDate")
    }
}
