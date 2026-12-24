import Foundation
import CryptoKit
import Darwin

// App Group JSON state & spec store (<2ms, ~1KB) for WidgetKit/AppIntents.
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
    public func stateURL(widgetId: String) -> URL { snapshotsDir.appendingPathComponent("\(widgetId)-v2-state.json") }
    public func legacySnapshotURL(widgetId: String) -> URL { snapshotsDir.appendingPathComponent("\(widgetId).json") }
    public func specURL(widgetId: String) -> URL { snapshotsDir.appendingPathComponent("\(widgetId)-spec.json") }
    public func shortcutPayloadURL(sourceId: String) -> URL { snapshotsDir.appendingPathComponent("shortcut-\(sourceId).json") }
    public func imageURL(forKey key: String) -> URL { imagesDir.appendingPathComponent("\(key).img") }

    public static func mediaCacheKey(for identifier: String) -> String {
        let digest = SHA256.hash(data: Data(identifier.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    private var encoder: JSONEncoder { JSONCoders.sortedISOEncoder }
    private var decoder: JSONDecoder { JSONCoders.isoDecoder }

    @discardableResult
    public func saveState(_ state: WidgetState) -> WidgetState {
        withStateLock(widgetId: state.widgetId) {
            let current = loadStateLocked(widgetId: state.widgetId)
            if let current,
               state.revision < current.revision || state.updatedAt < current.updatedAt || state == current {
                return current
            }
            var saved = state
            saved.revision = max(current?.revision ?? 0, state.revision) + 1
            writeAtomic(try? encoder.encode(saved), to: stateURL(widgetId: state.widgetId))
            return saved
        }
    }

    public func loadState(widgetId: String) -> WidgetState? {
        withStateLock(widgetId: widgetId) { loadStateLocked(widgetId: widgetId) }
    }

    public func saveSpec(_ spec: WidgetSpec) {
        queue.sync { writeAtomic(try? encoder.encode(spec), to: specURL(widgetId: spec.id)) }
    }

    public func loadSpec(widgetId: String) -> WidgetSpec? {
        queue.sync { load(WidgetSpec.self, from: specURL(widgetId: widgetId)) }
    }

    /// Detects a format-1 spec file left on disk without mutating or deleting it.
    public func loadLegacySpec(widgetId: String) -> LegacyV1WidgetPayload? {
        queue.sync {
            guard let specData = try? Data(contentsOf: specURL(widgetId: widgetId)) else { return nil }
            let snapData = try? Data(contentsOf: legacySnapshotURL(widgetId: widgetId))
            return LegacyV1WidgetPayload.detect(
                idFallback: widgetId,
                titleFallback: "Legacy Widget",
                specData: specData,
                snapshotData: snapData
            )
        }
    }

    public func deleteWidgetFiles(widgetId: String) {
        withStateLock(widgetId: widgetId) {
            try? FileManager.default.removeItem(at: stateURL(widgetId: widgetId))
            try? FileManager.default.removeItem(at: legacySnapshotURL(widgetId: widgetId))
            try? FileManager.default.removeItem(at: specURL(widgetId: widgetId))
        }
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

    public func saveShortcutPayload(sourceId: String, data: Data) {
        let safe = WidgetDataRefresher.capabilityId(for: sourceId)
        queue.sync { writeAtomic(data, to: shortcutPayloadURL(sourceId: safe)) }
    }

    public func loadShortcutPayload(sourceId: String) -> Data? {
        let safe = WidgetDataRefresher.capabilityId(for: sourceId)
        return queue.sync { try? Data(contentsOf: shortcutPayloadURL(sourceId: safe)) }
    }

    public func deleteShortcutPayload(sourceId: String) {
        let safe = WidgetDataRefresher.capabilityId(for: sourceId)
        queue.sync { try? FileManager.default.removeItem(at: shortcutPayloadURL(sourceId: safe)) }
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

    /// Mutates typed WidgetState under a process-shared file lock (AppIntents run in an extension process).
    @discardableResult
    public func mutateState(widgetId: String, _ mutate: (inout WidgetState) -> Void) -> WidgetState? {
        withStateLock(widgetId: widgetId) { () -> WidgetState? in
            var st = loadStateLocked(widgetId: widgetId) ?? WidgetState(widgetId: widgetId)
            mutate(&st)
            st.revision += 1
            st.updatedAt = Date()
            if let data = try? encoder.encode(st) { writeAtomic(data, to: stateURL(widgetId: widgetId)) }
            return st
        }
    }

    /// Loads spec + state and applies a typed v2 action atomically under flock.
    @discardableResult
    public func applyWidgetAction(widgetId: String, action: WidgetAction) -> WidgetState? {
        withStateLock(widgetId: widgetId) { () -> WidgetState? in
            guard let spec = load(WidgetSpec.self, from: specURL(widgetId: widgetId)) else { return nil }
            let current = loadStateLocked(widgetId: widgetId)?.reconciled(with: spec) ?? WidgetRuntime.initialState(for: spec, widgetId: widgetId)
            var next = WidgetRuntime.applyAction(spec: spec, state: current, action: action)
            next.widgetId = widgetId
            next.revision = current.revision + 1
            next.updatedAt = Date()
            if let data = try? encoder.encode(next) { writeAtomic(data, to: stateURL(widgetId: widgetId)) }
            return next
        }
    }

    private func loadStateLocked(widgetId: String) -> WidgetState? {
        load(WidgetState.self, from: stateURL(widgetId: widgetId))
    }

    private func withStateLock<T>(widgetId: String, _ body: () -> T) -> T {
        queue.sync {
            let lockURL = stateURL(widgetId: widgetId).appendingPathExtension("lock")
            try? FileManager.default.createDirectory(at: snapshotsDir, withIntermediateDirectories: true)
            let fd = open(lockURL.path, O_CREAT | O_RDWR, mode_t(0o600))
            guard fd >= 0 else { return body() }
            var result = flock(fd, LOCK_EX)
            while result == -1 && errno == EINTR { result = flock(fd, LOCK_EX) }
            guard result == 0 else {
                close(fd)
                return body()
            }
            defer {
                _ = flock(fd, LOCK_UN)
                close(fd)
            }
            return body()
        }
    }

    private func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func writeAtomic(_ data: Data?, to url: URL) {
        guard let data else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic])
    }

    // MARK: - Shared UserDefaults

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

    public static var pauseAfter7DaysInactive: Bool {
        get { defaults.bool(forKey: "privacy.pauseAfter7DaysInactive") }
        set { defaults.set(newValue, forKey: "privacy.pauseAfter7DaysInactive") }
    }

    public static var allowRoundedLocation: Bool {
        get { defaults.bool(forKey: "privacy.allowRoundedLocation") }
        set { defaults.set(newValue, forKey: "privacy.allowRoundedLocation") }
    }
}
