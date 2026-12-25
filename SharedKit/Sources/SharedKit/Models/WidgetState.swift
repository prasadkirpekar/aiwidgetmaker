import Foundation

// Widget Engine v2 typed runtime state & evaluator.
// Exact 1-for-1 port of BackendProxy/src/engine/runtime/{types,evaluate,interpolate,actions}.ts.

public enum StateValue: Codable, Equatable, Sendable {
    case number(Double)
    case text(String)
    case flag(Bool)
    case null
    case list([String])
    case series([Double])
    case checklist([ChecklistEntry])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() {
            self = .null
        } else if let b = try? c.decode(Bool.self) {
            self = .flag(b)
        } else if let n = try? c.decode(Double.self) {
            self = .number(n == 0 ? 0 : n)
        } else if let s = try? c.decode(String.self) {
            self = .text(s)
        } else if let rawArray = try? c.decode([JSONValue].self) {
            if rawArray.isEmpty {
                self = .list([])
            } else if let items = try? c.decode([ChecklistEntry].self) {
                self = .checklist(items)
            } else if let nums = try? c.decode([Double].self) {
                self = .series(nums.map { $0 == 0 ? 0 : $0 })
            } else if let strs = try? c.decode([String].self) {
                self = .list(strs)
            } else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unsupported StateValue array")
            }
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Unsupported StateValue")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .number(let n): try c.encode(n == 0 ? 0 : n)
        case .text(let s): try c.encode(s)
        case .flag(let b): try c.encode(b)
        case .null: try c.encodeNil()
        case .list(let items): try c.encode(items)
        case .series(let nums): try c.encode(nums.map { $0 == 0 ? 0 : $0 })
        case .checklist(let items): try c.encode(items)
        }
    }

    public static func == (lhs: StateValue, rhs: StateValue) -> Bool {
        switch (lhs, rhs) {
        case (.number(let a), .number(let b)):
            return (a == 0 ? 0 : a) == (b == 0 ? 0 : b)
        case (.text(let a), .text(let b)):
            return a == b
        case (.flag(let a), .flag(let b)):
            return a == b
        case (.null, .null):
            return true
        case (.list(let a), .list(let b)):
            return a == b
        case (.series(let a), .series(let b)):
            return a == b
        case (.checklist(let a), .checklist(let b)):
            return a == b
        // Untyped JSON empty arrays round-trip ambiguously as [] across list/series/checklist
        case (.list(let a), .series(let b)) where a.isEmpty && b.isEmpty: return true
        case (.series(let a), .list(let b)) where a.isEmpty && b.isEmpty: return true
        case (.list(let a), .checklist(let b)) where a.isEmpty && b.isEmpty: return true
        case (.checklist(let a), .list(let b)) where a.isEmpty && b.isEmpty: return true
        case (.series(let a), .checklist(let b)) where a.isEmpty && b.isEmpty: return true
        case (.checklist(let a), .series(let b)) where a.isEmpty && b.isEmpty: return true
        default:
            return false
        }
    }

    public var isEmptyArray: Bool {
        switch self {
        case .list(let a): return a.isEmpty
        case .series(let a): return a.isEmpty
        case .checklist(let a): return a.isEmpty
        default: return false
        }
    }
}

public struct StateUndoKeySnapshot: Codable, Equatable, Sendable {
    public var key: String
    public var previous: StateValue

    public init(key: String, previous: StateValue) {
        self.key = key
        self.previous = previous
    }
}

public struct StateUndoEntry: Codable, Equatable, Sendable {
    public var key: String?
    public var previous: StateValue?
    public var batch: [StateUndoKeySnapshot]?

    public init(key: String, previous: StateValue) {
        self.key = key
        self.previous = previous
        self.batch = nil
    }

    public init(batch: [StateUndoKeySnapshot]) {
        self.key = nil
        self.previous = nil
        self.batch = batch
    }
}

public struct WidgetState: Codable, Equatable, Sendable {
    public var widgetId: String
    public var revision: UInt64
    public var updatedAt: Date
    public var lastError: String?
    public var values: [String: StateValue]
    public var undo: [StateUndoEntry]

    private enum CodingKeys: String, CodingKey {
        case widgetId, revision, updatedAt, lastError, values, undo
    }

    public init(
        widgetId: String = "",
        revision: UInt64 = 0,
        updatedAt: Date = Date(),
        lastError: String? = nil,
        values: [String: StateValue] = [:],
        undo: [StateUndoEntry] = []
    ) {
        self.widgetId = widgetId
        self.revision = revision
        self.updatedAt = updatedAt
        self.lastError = lastError
        self.values = values
        self.undo = undo
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        widgetId = try c.decodeIfPresent(String.self, forKey: .widgetId) ?? ""
        revision = try c.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        lastError = try c.decodeIfPresent(String.self, forKey: .lastError)
        values = try c.decodeIfPresent([String: StateValue].self, forKey: .values) ?? [:]
        undo = try c.decodeIfPresent([StateUndoEntry].self, forKey: .undo) ?? []
    }

    /// Reconciles empty untyped JSON arrays with declared state types.
    public func reconciled(with spec: WidgetSpec) -> WidgetState {
        var copy = self
        for decl in spec.state {
            if let existing = copy.values[decl.key], existing.isEmptyArray {
                switch decl.stateType {
                case .list: copy.values[decl.key] = .list([])
                case .series: copy.values[decl.key] = .series([])
                case .checklist: copy.values[decl.key] = .checklist([])
                default: break
                }
            }
        }
        return copy
    }
}

public enum WidgetRuntime {
    public static let maxUndo = 20

    private static let months = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ]

    private static let isoDateRegex = try! NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:\d{2})?)?$"#
    )
    private static let placeholderRegex = try! NSRegularExpression(
        pattern: #"\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}"#
    )

    private static let isoFullFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoFull: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()
    private static let isoDateOnly: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    private static let isoSpaceDateTime: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()
    private static let utcCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    public static func parseISODate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let d = isoFullFractional.date(from: trimmed) { return d }
        if let d = isoFull.date(from: trimmed) { return d }
        if let d = isoDateOnly.date(from: trimmed) { return d }
        if let d = isoSpaceDateTime.date(from: trimmed) { return d }
        return nil
    }

    // MARK: - Initial State

    public static func initialState(for spec: WidgetSpec, widgetId: String? = nil) -> WidgetState {
        var values: [String: StateValue] = [:]
        for decl in spec.state {
            values[decl.key] = initialValue(for: decl)
        }
        return WidgetState(widgetId: widgetId ?? spec.id, values: values, undo: [])
    }

    public static func initialValue(for decl: WidgetStateDecl) -> StateValue {
        switch decl {
        case .number(_, let initial, _, _, _): return .number(initial == 0 ? 0 : initial)
        case .text(_, let initial, _): return .text(initial)
        case .flag(_, let initial, _): return .flag(initial)
        case .choice(_, _, let initial, _): return .text(initial)
        case .date(_, let initial, _): return initial.map(StateValue.text) ?? .null
        case .list(_, let initial, _): return .list(initial)
        case .series(_, let initial, _): return .series(initial.map { $0 == 0 ? 0 : $0 })
        case .checklist(_, let initial, _): return .checklist(initial)
        }
    }

    // MARK: - Number Formatting (JS Math.round parity)

    public static func jsRound(_ x: Double) -> Double {
        let r = floor(x + 0.5)
        return r == 0 ? 0 : r
    }

    public static func formatRuntimeNumber(_ n: Double) -> String {
        guard n.isFinite else { return "0" }
        let normalized = n == 0 ? 0 : n
        if normalized.rounded(.towardZero) == normalized && abs(normalized) < 1e15 {
            return String(Int64(normalized))
        }
        let rounded = jsRound(normalized * 100) / 100
        if rounded.rounded(.towardZero) == rounded && abs(rounded) < 1e15 {
            return String(Int64(rounded))
        }
        var s = String(format: "%.2f", rounded)
        while s.last == "0" { s.removeLast() }
        if s.last == "." { s.removeLast() }
        return s
    }

    // MARK: - Expression Evaluation

    private static func asNumber(_ v: StateValue) -> Double? {
        if case .number(let n) = v, n.isFinite { return n }
        return nil
    }

    private static func asBool(_ v: StateValue) -> Bool? {
        if case .flag(let b) = v { return b }
        return nil
    }

    private static func isNonEmpty(_ v: StateValue) -> Bool {
        switch v {
        case .null: return false
        case .text(let s): return !s.isEmpty
        case .list(let a): return !a.isEmpty
        case .series(let a): return !a.isEmpty
        case .checklist(let a): return !a.isEmpty
        case .number, .flag: return true
        }
    }

    /// Matches `valueToString` in `evaluate.ts` (note: bool is "true"/"false" inside `concat`).
    private static func valueToString(_ v: StateValue) -> String {
        switch v {
        case .null: return ""
        case .number(let n): return formatRuntimeNumber(n)
        case .flag(let b): return b ? "true" : "false"
        case .text(let s): return s
        case .checklist(let items):
            let done = items.filter(\.done).count
            return "\(done)/\(items.count)"
        case .list(let items):
            return items.joined(separator: ", ")
        case .series(let nums):
            return nums.map(formatRuntimeNumber).joined(separator: ", ")
        }
    }

    private static let dateOnlyRegex = try! NSRegularExpression(
        pattern: #"^(\d{4})-(\d{2})-(\d{2})$"#
    )

    /// Parses an ISO date string into a local-calendar day index (UTC midnight of local Y-M-D),
    /// matching `evaluate.ts` and immune to DST transitions.
    private static func localCalendarDayMs(raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let ns = trimmed as NSString
        if let m = dateOnlyRegex.firstMatch(in: trimmed, options: [], range: NSRange(location: 0, length: ns.length)) {
            guard let y = Int(ns.substring(with: m.range(at: 1))),
                  let mo = Int(ns.substring(with: m.range(at: 2))),
                  let d = Int(ns.substring(with: m.range(at: 3))),
                  (1...12).contains(mo), (1...31).contains(d) else { return nil }
            var comps = DateComponents()
            comps.year = y; comps.month = mo; comps.day = d
            guard let utcDate = utcCalendar.date(from: comps) else { return nil }
            let check = utcCalendar.dateComponents([.year, .month, .day], from: utcDate)
            guard check.year == y, check.month == mo, check.day == d else { return nil }
            return utcDate.timeIntervalSince1970 * 1000.0
        }
        guard let parsed = parseISODate(trimmed) else { return nil }
        return localCalendarDayMs(date: parsed)
    }

    private static func localCalendarDayMs(date: Date) -> Double {
        let local = Calendar.current.dateComponents([.year, .month, .day], from: date)
        var utcComps = DateComponents()
        utcComps.year = local.year
        utcComps.month = local.month
        utcComps.day = local.day
        let floored = utcCalendar.date(from: utcComps) ?? date
        return floored.timeIntervalSince1970 * 1000.0
    }

    public static func evaluateExpr(
        _ expr: WidgetExpr,
        scope: [String: StateValue],
        now: Date = Date()
    ) -> StateValue {
        switch expr {
        case .null: return .null
        case .number(let n): return .number(n == 0 ? 0 : n)
        case .string(let s): return .text(s)
        case .bool(let b): return .flag(b)
        case .ref(let key): return scope[key] ?? .null
        case .op(let op, let args):
            if op == .if {
                guard args.count == 3 else { return .null }
                let cond = evaluateExpr(args[0], scope: scope, now: now)
                return cond == .flag(true)
                    ? evaluateExpr(args[1], scope: scope, now: now)
                    : evaluateExpr(args[2], scope: scope, now: now)
            }

            let vals = args.map { evaluateExpr($0, scope: scope, now: now) }
            switch op {
            case .add:
                var sum = 0.0
                for v in vals {
                    guard let n = asNumber(v) else { return .null }
                    sum += n
                }
                return .number(sum == 0 ? 0 : sum)
            case .sub:
                guard vals.count >= 2, let a = asNumber(vals[0]), let b = asNumber(vals[1]) else { return .null }
                let r = a - b
                return .number(r == 0 ? 0 : r)
            case .mul:
                var prod = 1.0
                for v in vals {
                    guard let n = asNumber(v) else { return .null }
                    prod *= n
                }
                return .number(prod == 0 ? 0 : prod)
            case .div:
                guard vals.count >= 2, let a = asNumber(vals[0]), let b = asNumber(vals[1]) else { return .null }
                return .number(b == 0 ? 0 : (a / b))
            case .min:
                let nums = vals.compactMap(asNumber)
                guard nums.count == vals.count, let m = nums.min() else { return .null }
                return .number(m == 0 ? 0 : m)
            case .max:
                let nums = vals.compactMap(asNumber)
                guard nums.count == vals.count, let m = nums.max() else { return .null }
                return .number(m == 0 ? 0 : m)
            case .abs:
                guard let v = vals.first, let n = asNumber(v) else { return .null }
                let out = Swift.abs(n)
                return .number(out == 0 ? 0 : out)
            case .round:
                guard vals.count >= 1, let n = asNumber(vals[0]) else { return .null }
                let decimals = vals.count >= 2 ? (asNumber(vals[1]) ?? 0) : 0
                let clamped = max(0, min(6, Int(decimals)))
                let factor = pow(10.0, Double(clamped))
                let out = jsRound(n * factor) / factor
                return .number(out == 0 ? 0 : out)
            case .concat:
                return .text(vals.map(valueToString).joined())
            case .plural:
                guard vals.count >= 3 else { return .text("") }
                guard let n = asNumber(vals[0]) else { return .text(valueToString(vals[2])) }
                let singular = valueToString(vals[1])
                let plural = valueToString(vals[2])
                if n == 0, vals.count >= 4, vals[3] != .null {
                    return .text(valueToString(vals[3]))
                }
                return .text(Swift.abs(n) == 1 ? singular : plural)
            case .coalesce:
                for v in vals where isNonEmpty(v) {
                    return v
                }
                return .null
            case .length:
                guard let v = vals.first else { return .number(0) }
                switch v {
                case .text(let s): return .number(Double(s.utf16.count))
                case .list(let a): return .number(Double(a.count))
                case .series(let a): return .number(Double(a.count))
                case .checklist(let a): return .number(Double(a.count))
                default: return .number(0)
                }
            case .countDone:
                guard let v = vals.first, case .checklist(let items) = v else { return .number(0) }
                return .number(Double(items.filter(\.done).count))
            case .eq:
                guard vals.count >= 2 else { return .flag(false) }
                return .flag(vals[0] == vals[1])
            case .gte:
                guard vals.count >= 2, let a = asNumber(vals[0]), let b = asNumber(vals[1]) else { return .flag(false) }
                return .flag(a >= b)
            case .lte:
                guard vals.count >= 2, let a = asNumber(vals[0]), let b = asNumber(vals[1]) else { return .flag(false) }
                return .flag(a <= b)
            case .and:
                let bools = vals.compactMap(asBool)
                guard bools.count == vals.count else { return .flag(false) }
                return .flag(bools.allSatisfy { $0 })
            case .or:
                let bools = vals.compactMap(asBool)
                guard bools.count == vals.count else { return .flag(false) }
                return .flag(bools.contains(true))
            case .not:
                guard let v = vals.first else { return .flag(true) }
                return .flag(v != .flag(true))
            case .exists:
                guard let v = vals.first else { return .flag(false) }
                return .flag(isNonEmpty(v))
            case .daysUntil:
                guard let v = vals.first, case .text(let raw) = v, let targetDayMs = localCalendarDayMs(raw: raw) else {
                    return .null
                }
                let diffMs = targetDayMs - localCalendarDayMs(date: now)
                return .number(jsRound(diffMs / 86_400_000.0))
            case .if:
                return .null
            }
        }
    }

    private static func collectRefs(_ expr: WidgetExpr, into out: inout Set<String>) {
        switch expr {
        case .ref(let key): out.insert(key)
        case .op(_, let args):
            for a in args { collectRefs(a, into: &out) }
        default: break
        }
    }

    public static func evaluateDerived(
        spec: WidgetSpec,
        values: [String: StateValue],
        now: Date = Date()
    ) -> [String: StateValue] {
        let decls = spec.derived ?? []
        if decls.isEmpty { return [:] }

        let byKey = Dictionary(uniqueKeysWithValues: decls.map { ($0.key, $0.expr) })
        var scope = values
        var derived: [String: StateValue] = [:]
        var visiting = Set<String>()
        var visited = Set<String>()

        func visit(_ key: String) {
            if visited.contains(key) || visiting.contains(key) { return }
            guard let expr = byKey[key] else { return }
            visiting.insert(key)
            var refs = Set<String>()
            collectRefs(expr, into: &refs)
            for r in refs where byKey[r] != nil {
                visit(r)
            }
            visiting.remove(key)
            visited.insert(key)
            let val = evaluateExpr(expr, scope: scope, now: now)
            derived[key] = val
            scope[key] = val
        }

        for d in decls { visit(d.key) }
        return derived
    }

    // MARK: - Placeholder Interpolation (matches interpolate.ts)

    private static func formatDateValue(_ raw: String) -> String {
        guard let d = parseISODate(raw) else { return raw }
        let comps = utcCalendar.dateComponents([.month, .day], from: d)
        guard let m = comps.month, let day = comps.day, (1...12).contains(m) else { return raw }
        return "\(months[m - 1]) \(day)"
    }

    public static func formatValueForDisplay(_ value: StateValue?, declaredType: String? = nil) -> String {
        guard let value else { return "—" }
        switch value {
        case .null:
            return "—"
        case .number(let n):
            return formatRuntimeNumber(n)
        case .flag(let b):
            return b ? "On" : "Off"
        case .text(let s):
            let range = NSRange(location: 0, length: s.utf16.count)
            if declaredType == "date" || isoDateRegex.firstMatch(in: s, options: [], range: range) != nil {
                return formatDateValue(s)
            }
            return s
        case .checklist(let items):
            let done = items.filter(\.done).count
            return "\(done)/\(items.count)"
        case .list(let items):
            return items.joined(separator: ", ")
        case .series(let nums):
            return nums.map(formatRuntimeNumber).joined(separator: ", ")
        }
    }

    public static func interpolate(
        _ text: String,
        values: [String: StateValue],
        derived: [String: StateValue] = [:],
        stateTypes: [String: String] = [:]
    ) -> String {
        guard text.contains("{") else { return text }
        let ns = text as NSString
        let matches = placeholderRegex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }

        var out = text as NSString
        for match in matches.reversed() {
            let key = ns.substring(with: match.range(at: 1))
            let inDerived = derived.keys.contains(key)
            let inValues = values.keys.contains(key)
            guard inDerived || inValues else { continue }
            let raw = inDerived ? derived[key] : values[key]
            let replacement = formatValueForDisplay(raw, declaredType: stateTypes[key])
            out = out.replacingCharacters(in: match.range, with: replacement) as NSString
        }
        return out as String
    }

    // MARK: - Actions (matches actions.ts)

    private static func applyLeafAction(
        spec: WidgetSpec,
        declByKey: [String: WidgetStateDecl],
        values: [String: StateValue],
        action: WidgetAction
    ) -> (nextValues: [String: StateValue], changed: [StateUndoKeySnapshot]) {
        switch action {
        case .increment(let key, let step, let wrap):
            guard case .number(_, let initial, let minVal, let maxVal, _) = declByKey[key] else {
                return (values, [])
            }
            let base: Double
            if case .number(let cur) = values[key], cur.isFinite {
                base = cur
            } else {
                base = initial
            }
            var next = base + step
            if wrap == true, let minVal, let maxVal {
                if next > maxVal { next = minVal }
                else if next < minVal { next = maxVal }
            } else {
                if let minVal, next < minVal { next = minVal }
                if let maxVal, next > maxVal { next = maxVal }
            }
            if next == base { return (values, []) }
            var out = values
            out[key] = .number(next == 0 ? 0 : next)
            return (out, [StateUndoKeySnapshot(key: key, previous: .number(base))])

        case .toggleItem(let key, let index):
            guard case .checklist = declByKey[key],
                  case .checklist(let cur) = values[key],
                  cur.indices.contains(index) else {
                return (values, [])
            }
            var nextList = cur
            nextList[index].done.toggle()
            var out = values
            out[key] = .checklist(nextList)
            return (out, [StateUndoKeySnapshot(key: key, previous: .checklist(cur))])

        case .toggleFlag(let key):
            guard case .flag(_, let initial, _) = declByKey[key] else { return (values, []) }
            let base: Bool
            if case .flag(let cur) = values[key] { base = cur } else { base = initial }
            var out = values
            out[key] = .flag(!base)
            return (out, [StateUndoKeySnapshot(key: key, previous: .flag(base))])

        case .cycle(let key):
            guard case .choice(_, let options, let initial, _) = declByKey[key], !options.isEmpty else {
                return (values, [])
            }
            let curStr: String
            if case .text(let s) = values[key] { curStr = s } else { curStr = initial }
            let idx = options.firstIndex(of: curStr) ?? -1
            let next = options[(idx + 1) % options.count]
            if next == curStr { return (values, []) }
            var out = values
            out[key] = .text(next)
            return (out, [StateUndoKeySnapshot(key: key, previous: .text(curStr))])

        case .set(let key, let scalar):
            guard let decl = declByKey[key] else { return (values, []) }
            let cur = values[key] ?? initialValue(for: decl)
            let target: StateValue
            switch (decl, scalar) {
            case (.choice(_, let options, _, _), .string(let s)):
                guard options.contains(s) else { return (values, []) }
                target = .text(s)
            case (.number(_, _, let minVal, let maxVal, _), .number(let rawN)):
                guard rawN.isFinite else { return (values, []) }
                var n = rawN
                if let minVal, n < minVal { n = minVal }
                if let maxVal, n > maxVal { n = maxVal }
                target = .number(n == 0 ? 0 : n)
            case (.text, .string(let s)):
                target = .text(s)
            case (.flag, .bool(let b)):
                target = .flag(b)
            default:
                return (values, [])
            }
            if cur == target { return (values, []) }
            var out = values
            out[key] = target
            return (out, [StateUndoKeySnapshot(key: key, previous: cur)])

        case .reset(let keys):
            let targets: [WidgetStateDecl] = {
                if let keys { return keys.compactMap { declByKey[$0] } }
                return spec.state.filter { $0.from == nil }
            }()
            var out = values
            var changed: [StateUndoKeySnapshot] = []
            for decl in targets {
                let prev = values[decl.key] ?? initialValue(for: decl)
                let initVal = initialValue(for: decl)
                if prev != initVal {
                    changed.append(StateUndoKeySnapshot(key: decl.key, previous: prev))
                    out[decl.key] = initVal
                }
            }
            return (out, changed)

        case .pushSeries(let key, let operand, let maxLength):
            guard case .series(_, let initial, _) = declByKey[key] else { return (values, []) }
            let numVal: Double? = {
                switch operand {
                case .literal(let d): return d.isFinite ? d : nil
                case .key(let refKey):
                    if case .number(let n) = values[refKey], n.isFinite { return n }
                    let derived = evaluateDerived(spec: spec, values: values)
                    if case .number(let n) = derived[refKey], n.isFinite { return n }
                    return nil
                }
            }()
            guard let numVal else { return (values, []) }
            let cur: [Double]
            if case .series(let arr) = values[key] { cur = arr } else { cur = initial }
            let cap = max(2, min(60, maxLength ?? 14))
            var nextArr = cur + [numVal == 0 ? 0 : numVal]
            if nextArr.count > cap {
                nextArr.removeFirst(nextArr.count - cap)
            }
            var out = values
            out[key] = .series(nextArr)
            return (out, [StateUndoKeySnapshot(key: key, previous: .series(cur))])

        default:
            return (values, [])
        }
    }

    public static func applyAction(
        spec: WidgetSpec,
        state: WidgetState,
        action: WidgetAction
    ) -> WidgetState {
        let declByKey = Dictionary(uniqueKeysWithValues: spec.state.map { ($0.key, $0) })

        func pushUndo(_ entry: StateUndoEntry, nextValues: [String: StateValue]) -> WidgetState {
            var undo = state.undo
            undo.append(entry)
            if undo.count > maxUndo {
                undo.removeFirst(undo.count - maxUndo)
            }
            var next = state
            next.values = nextValues
            next.undo = undo
            next.updatedAt = Date()
            return next
        }

        switch action {
        case .increment, .toggleItem, .toggleFlag, .cycle, .set, .reset, .pushSeries:
            let res = applyLeafAction(spec: spec, declByKey: declByKey, values: state.values, action: action)
            guard !res.changed.isEmpty else { return state }
            let entry = res.changed.count == 1
                ? StateUndoEntry(key: res.changed[0].key, previous: res.changed[0].previous)
                : StateUndoEntry(batch: res.changed)
            return pushUndo(entry, nextValues: res.nextValues)

        case .batch(let actions):
            var curValues = state.values
            var firstOrder: [String] = []
            var firstSnapshot: [String: StateValue] = [:]
            for step in actions {
                let res = applyLeafAction(spec: spec, declByKey: declByKey, values: curValues, action: step)
                for c in res.changed {
                    if firstSnapshot[c.key] == nil {
                        firstOrder.append(c.key)
                        firstSnapshot[c.key] = c.previous
                    }
                }
                curValues = res.nextValues
            }
            guard !firstOrder.isEmpty else { return state }
            let snaps = firstOrder.compactMap { k in firstSnapshot[k].map { StateUndoKeySnapshot(key: k, previous: $0) } }
            let entry = snaps.count == 1
                ? StateUndoEntry(key: snaps[0].key, previous: snaps[0].previous)
                : StateUndoEntry(batch: snaps)
            return pushUndo(entry, nextValues: curValues)

        case .undo:
            guard let last = state.undo.last else { return state }
            var next = state
            if let batch = last.batch, !batch.isEmpty {
                for item in batch {
                    next.values[item.key] = item.previous
                }
            } else if let key = last.key, let prev = last.previous {
                next.values[key] = prev
            }
            next.undo.removeLast()
            next.updatedAt = Date()
            return next

        case .openURL, .refresh, .askAI, .confirmWrite:
            return state
        }
    }
}
