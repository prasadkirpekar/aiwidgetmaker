import Foundation

// LLD §5.3 — Fast JSON runtime state stored in App Group snapshots/<id>.json.
// WidgetKit + AppIntents read/write ONLY this file (never SwiftData/SQLite).
public struct CounterUndoEntry: Codable, Equatable, Sendable {
    public var key: String
    public var previousValue: Double?
    public init(key: String, previousValue: Double? = nil) {
        self.key = key
        self.previousValue = previousValue
    }
}

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var widgetId: String
    public var revision: UInt64
    public var updatedAt: Date
    public var lastError: String?
    public var strings: [String: String]
    public var numbers: [String: Double]
    public var stringArrays: [String: [String]]
    public var numberArrays: [String: [Double]]
    public var timestamps: [String: Date]
    public var checklists: [String: [ChecklistEntry]]
    public var undoStack: [CounterUndoEntry]

    private enum CodingKeys: String, CodingKey {
        case widgetId, revision, updatedAt, lastError, strings, numbers
        case stringArrays, numberArrays, timestamps, checklists, undoStack
    }

    public init(widgetId: String, revision: UInt64 = 0, updatedAt: Date = Date(), lastError: String? = nil,
                strings: [String: String] = [:], numbers: [String: Double] = [:],
                stringArrays: [String: [String]] = [:],
                numberArrays: [String: [Double]] = [:],
                timestamps: [String: Date] = [:],
                checklists: [String: [ChecklistEntry]] = [:],
                undoStack: [CounterUndoEntry] = []) {
        self.widgetId = widgetId; self.revision = revision; self.updatedAt = updatedAt; self.lastError = lastError
        self.strings = strings; self.numbers = numbers
        self.stringArrays = stringArrays; self.numberArrays = numberArrays
        self.timestamps = timestamps; self.checklists = checklists
        self.undoStack = undoStack
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        widgetId = try c.decodeIfPresent(String.self, forKey: .widgetId) ?? ""
        revision = try c.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        lastError = try c.decodeIfPresent(String.self, forKey: .lastError)
        strings = try c.decodeIfPresent([String: String].self, forKey: .strings) ?? [:]
        numbers = try c.decodeIfPresent([String: Double].self, forKey: .numbers) ?? [:]
        stringArrays = try c.decodeIfPresent([String: [String]].self, forKey: .stringArrays) ?? [:]
        numberArrays = try c.decodeIfPresent([String: [Double]].self, forKey: .numberArrays) ?? [:]
        timestamps = try c.decodeIfPresent([String: Date].self, forKey: .timestamps) ?? [:]
        checklists = try c.decodeIfPresent([String: [ChecklistEntry]].self, forKey: .checklists) ?? [:]
        undoStack = try c.decodeIfPresent([CounterUndoEntry].self, forKey: .undoStack) ?? []
    }

    private var primaryChecklist: [ChecklistEntry] {
        checklists["tasks"] ?? checklists.values.first ?? []
    }

    public var tasksRemaining: Int { primaryChecklist.filter { !$0.done }.count }
    public var completedCount: Int { primaryChecklist.filter(\.done).count }

    public func formattedNumber(for key: String) -> String? {
        guard let v = numbers[key] else { return nil }
        return Self.formatNumber(v)
    }

    public static func formatNumber(_ value: Double) -> String {
        if value.isFinite && value.rounded() == value && abs(value) < 1e12 {
            return "\(Int(value))"
        }
        let s = String(format: "%.2f", value)
        if s.contains(".") {
            var trimmed = s
            while trimmed.last == "0" { trimmed.removeLast() }
            if trimmed.last == "." { trimmed.removeLast() }
            return trimmed
        }
        return s
    }

    public func checklist(for key: String) -> [ChecklistEntry] {
        checklists[key] ?? []
    }
}

public struct ChecklistEntry: Codable, Equatable, Sendable {
    public var label: String
    public var done: Bool
    public init(label: String, done: Bool) { self.label = label; self.done = done }
}

/// Pure template interpolation resolving `{key}` placeholders from `WidgetSnapshot`.
public enum SnapshotInterpolator {
    public static func resolve(_ text: String, snapshot: WidgetSnapshot) -> String {
        guard text.contains("{") else { return text }
        var out = ""
        out.reserveCapacity(text.count)
        var i = text.startIndex
        while i < text.endIndex {
            if text[i] == "{", let close = text[i...].firstIndex(of: "}") {
                let tokenStart = text.index(after: i)
                let token = String(text[tokenStart..<close])
                if !token.isEmpty, isValidToken(token), let replacement = value(for: token, snapshot: snapshot) {
                    out.append(replacement)
                    i = text.index(after: close)
                    continue
                }
            }
            out.append(text[i])
            i = text.index(after: i)
        }
        return out
    }

    private static func isValidToken(_ token: String) -> Bool {
        token.unicodeScalars.allSatisfy {
            ($0.value >= 48 && $0.value <= 57) || // 0-9
            ($0.value >= 65 && $0.value <= 90) || // A-Z
            ($0.value >= 97 && $0.value <= 122) || // a-z
            $0 == "_" || $0 == "." || $0 == "-"
        }
    }

    private static func value(for token: String, snapshot: WidgetSnapshot) -> String? {
        if let s = snapshot.strings[token] { return s }
        if let n = snapshot.formattedNumber(for: token) { return n }
        switch token {
        case "tasksRemaining": return "\(snapshot.tasksRemaining)"
        case "completedCount": return "\(snapshot.completedCount)"
        case "totalCount": return "\(snapshot.checklists["tasks"]?.count ?? snapshot.checklists.values.first?.count ?? 0)"
        default: return nil
        }
    }
}

/// Pure snapshot mutations shared by the app UI, AppIntents and WidgetKit.
/// Kept free of SwiftData / network so unit tests can assert exact behaviour (LLD §11.2).
public enum SnapshotMutator {
    public static func increment(_ snap: inout WidgetSnapshot, counterKey: String, step: Double = 1, minValue: Double? = nil, maxValue: Double? = nil, wrapToZero: Bool = false) {
        let prev = snap.numbers[counterKey]
        snap.undoStack.append(CounterUndoEntry(key: counterKey, previousValue: prev))
        let raw = (prev ?? 0) + step
        var value = (raw * 10_000).rounded() / 10_000
        if let minValue, value < minValue { value = minValue }
        if let maxValue, value > maxValue { value = wrapToZero ? 0 : maxValue }
        snap.numbers[counterKey] = value
        refreshDerivedLabels(&snap)
        snap.updatedAt = Date()
    }

    public static func undo(_ snap: inout WidgetSnapshot) {
        guard let entry = snap.undoStack.popLast() else { return }
        if let prev = entry.previousValue {
            snap.numbers[entry.key] = prev
        } else {
            snap.numbers.removeValue(forKey: entry.key)
        }
        refreshDerivedLabels(&snap)
        snap.updatedAt = Date()
    }

    public static func toggleChecklist(_ snap: inout WidgetSnapshot, itemsKey: String = "tasks", index: Int) {
        let key = itemsKey.isEmpty ? "tasks" : itemsKey
        guard var list = snap.checklists[key], list.indices.contains(index) else { return }
        list[index].done.toggle()
        snap.checklists[key] = list
        refreshDerivedLabels(&snap, activeChecklistKey: key)
        snap.updatedAt = Date()
    }

    public static func isFlagOn(_ snap: WidgetSnapshot, flagKey: String) -> Bool {
        if let num = snap.numbers[flagKey] { return num != 0 }
        return snap.strings[flagKey]?.lowercased() == "true"
    }

    public static func toggleFlag(_ snap: inout WidgetSnapshot, flagKey: String) {
        let next = !isFlagOn(snap, flagKey: flagKey)
        snap.numbers[flagKey] = next ? 1 : 0
        snap.strings[flagKey] = next ? "true" : "false"
        snap.updatedAt = Date()
    }

    public static func cycleState(_ snap: inout WidgetSnapshot, stateKey: String, options: [String]) {
        guard !options.isEmpty else { return }
        let current = snap.strings[stateKey]
        let currentIdx = current.flatMap { options.firstIndex(of: $0) } ?? -1
        snap.strings[stateKey] = options[(currentIdx + 1) % options.count]
        snap.updatedAt = Date()
    }

    public static func setState(_ snap: inout WidgetSnapshot, stateKey: String, value: String) {
        snap.strings[stateKey] = value
        snap.updatedAt = Date()
    }

    /// Recomputes labels the widgets display (water "6 of 8 cups", pickleball win %,
    /// launch "2 tasks left" / dot matrix counts) so every surface stays consistent.
    public static func refreshDerivedLabels(_ snap: inout WidgetSnapshot, activeChecklistKey: String? = nil) {
        if let cups = snap.numbers["cups"], let goal = snap.numbers["goal"] {
            let cupsStr = WidgetSnapshot.formatNumber(cups)
            let goalStr = WidgetSnapshot.formatNumber(goal)
            snap.strings["cupsLabel"] = "\(cupsStr) of \(goalStr) cups"
            let remaining = max(0, goal - cups)
            let remainingStr = WidgetSnapshot.formatNumber(remaining)
            snap.strings["goalSubtitle"] = cups >= goal ? "Daily goal reached!" : "\(remainingStr) cup\(remaining == 1 ? "" : "s") to goal"
        }
        if let wins = snap.numbers["wins"], let losses = snap.numbers["losses"] {
            let total = wins + losses
            let pct = total > 0 ? Int(round(wins / total * 100)) : 0
            snap.strings["winPctLabel"] = "Pickleball · \(pct)% won"
        }
        let items = activeChecklistKey.flatMap { snap.checklists[$0] } ?? snap.checklists["tasks"] ?? snap.checklists.values.first ?? []
        if !items.isEmpty {
            let completed = items.filter(\.done).count
            let left = items.count - completed
            snap.numbers["completedCount"] = Double(completed)
            snap.numbers["totalCount"] = Double(items.count)
            snap.strings["tasksRemainingLabel"] = "\(left) task\(left == 1 ? "" : "s") left"
        }
    }
}
