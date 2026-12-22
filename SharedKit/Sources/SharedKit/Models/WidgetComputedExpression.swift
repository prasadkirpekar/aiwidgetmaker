import Foundation

/// Safe, bounded, non-executable derived value expressions evaluated against `WidgetSnapshot`.
/// Enables live reactive numbers, percentages, counts, and labels (e.g. `"remaining": max(0, goal - cups)`)
/// with zero embedded JavaScript or network access.
public enum WidgetComputedOp: String, Codable, Sendable, CaseIterable {
    case add, sub, mul, div, min, max, round
    case coalesce, concat, `if`
    case length, countWhere
}

public indirect enum WidgetComputedValue: Equatable, Sendable {
    case number(Double)
    case string(String)
    case bool(Bool)
    case null
    case bind(String)
    case expr(WidgetComputedExpression)

    public var isBind: Bool {
        if case .bind = self { return true }
        return false
    }

    public func referencedKeys(into set: inout Set<String>) {
        switch self {
        case .bind(let key):
            set.insert(key)
        case .expr(let ex):
            ex.referencedKeys(into: &set)
        default:
            break
        }
    }

    public func nodeCount() -> Int {
        switch self {
        case .expr(let ex): return ex.nodeCount()
        default: return 1
        }
    }

    public func depth() -> Int {
        switch self {
        case .expr(let ex): return ex.depth()
        default: return 1
        }
    }
}

public struct WidgetComputedExpression: Equatable, Sendable {
    public var op: WidgetComputedOp
    public var args: [WidgetComputedValue]

    public init(op: WidgetComputedOp, args: [WidgetComputedValue]) {
        self.op = op
        self.args = args
    }

    public func referencedKeys(into set: inout Set<String>) {
        for arg in args { arg.referencedKeys(into: &set) }
    }

    public func nodeCount() -> Int {
        1 + args.reduce(0) { $0 + $1.nodeCount() }
    }

    public func depth() -> Int {
        guard let deepest = args.map({ $0.depth() }).max() else { return 1 }
        return 1 + deepest
    }
}

extension WidgetComputedExpression: Codable {
    private enum CodingKeys: String, CodingKey { case op, args }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        op = try c.decode(WidgetComputedOp.self, forKey: .op)
        args = try c.decode([WidgetComputedValue].self, forKey: .args)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(op, forKey: .op)
        try c.encode(args, forKey: .args)
    }
}

extension WidgetComputedValue: Codable {
    private enum CodingKeys: String, CodingKey { case bind = "$bind", expr = "$expr" }

    public init(from decoder: Decoder) throws {
        if let c = try? decoder.container(keyedBy: CodingKeys.self) {
            if c.contains(.bind) {
                self = .bind(try c.decode(String.self, forKey: .bind))
                return
            }
            if c.contains(.expr) {
                self = .expr(try c.decode(WidgetComputedExpression.self, forKey: .expr))
                return
            }
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Object in computed value must contain '$bind' or '$expr'.")
            )
        }
        let s = try decoder.singleValueContainer()
        if s.decodeNil() { self = .null; return }
        if let b = try? s.decode(Bool.self) { self = .bool(b); return }
        if let n = try? s.decode(Double.self) { self = .number(n); return }
        if let str = try? s.decode(String.self) { self = .string(str); return }
        throw DecodingError.dataCorruptedError(in: s, debugDescription: "Unsupported WidgetComputedValue.")
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .number(let n):
            var s = encoder.singleValueContainer(); try s.encode(n)
        case .string(let str):
            var s = encoder.singleValueContainer(); try s.encode(str)
        case .bool(let b):
            var s = encoder.singleValueContainer(); try s.encode(b)
        case .null:
            var s = encoder.singleValueContainer(); try s.encodeNil()
        case .bind(let key):
            var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(key, forKey: .bind)
        case .expr(let ex):
            var c = encoder.container(keyedBy: CodingKeys.self); try c.encode(ex, forKey: .expr)
        }
    }
}

public enum WidgetComputedEvaluator {
    private enum Result {
        case number(Double)
        case string(String)
        case bool(Bool)
        case null

        var asNumber: Double? {
            switch self {
            case .number(let n) where n.isFinite: return n
            case .string(let s): return Double(s.trimmingCharacters(in: .whitespaces))
            case .bool(let b): return b ? 1 : 0
            case .null, .number: return nil
            }
        }

        var asBool: Bool {
            switch self {
            case .bool(let b): return b
            case .number(let n): return n.isFinite && n != 0
            case .string(let s): return !s.isEmpty && s.lowercased() != "false" && s != "0"
            case .null: return false
            }
        }

        var asFormattedString: String {
            switch self {
            case .string(let s): return s
            case .number(let n):
                guard n.isFinite else { return "0" }
                if n == n.rounded() && abs(n) < 1_000_000_000 {
                    return String(Int(n))
                }
                return String(format: "%.1f", n)
            case .bool(let b): return b ? "true" : "false"
            case .null: return ""
            }
        }

        var isPresent: Bool {
            switch self {
            case .null: return false
            case .string(let s): return !s.isEmpty
            default: return true
            }
        }
    }

    /// Evaluates `computed` definitions in topological order and returns a snapshot copy
    /// with derived values overlaid into `numbers` / `strings`. Never mutates persisted state.
    public static func resolve(_ computed: [String: WidgetComputedExpression], on base: WidgetSnapshot) -> WidgetSnapshot {
        guard !computed.isEmpty else { return base }
        var out = base
        var resolved: [String: Result] = [:]
        var visiting: Set<String> = []

        func evalKey(_ key: String) -> Result {
            if let cached = resolved[key] { return cached }
            if let expr = computed[key], !visiting.contains(key) {
                visiting.insert(key)
                let val = evalExpr(expr)
                visiting.remove(key)
                resolved[key] = val
                return val
            }
            if let n = out.numbers[key] { return .number(n) }
            if let s = out.strings[key] { return .string(s) }
            return .null
        }

        func evalValue(_ value: WidgetComputedValue) -> Result {
            switch value {
            case .number(let n): return n.isFinite ? .number(n) : .null
            case .string(let s): return .string(s)
            case .bool(let b): return .bool(b)
            case .null: return .null
            case .bind(let key): return evalKey(key)
            case .expr(let expr): return evalExpr(expr)
            }
        }

        func evalExpr(_ expr: WidgetComputedExpression) -> Result {
            let args = expr.args
            switch expr.op {
            case .add:
                let sum = args.compactMap { evalValue($0).asNumber }.reduce(0, +)
                return sum.isFinite ? .number(sum) : .number(0)
            case .sub:
                guard let first = args.first.flatMap({ evalValue($0).asNumber }) else { return .number(0) }
                let result = args.dropFirst().compactMap { evalValue($0).asNumber }.reduce(first, -)
                return result.isFinite ? .number(result) : .number(0)
            case .mul:
                guard !args.isEmpty else { return .number(0) }
                let nums = args.compactMap { evalValue($0).asNumber }
                guard nums.count == args.count else { return .number(0) }
                let result = nums.reduce(1, *)
                return result.isFinite ? .number(result) : .number(0)
            case .div:
                guard args.count >= 2,
                      let num = evalValue(args[0]).asNumber,
                      let den = evalValue(args[1]).asNumber,
                      den != 0 else { return .number(0) }
                let result = num / den
                return result.isFinite ? .number(result) : .number(0)
            case .min:
                let nums = args.compactMap { evalValue($0).asNumber }
                return .number(nums.min() ?? 0)
            case .max:
                let nums = args.compactMap { evalValue($0).asNumber }
                return .number(nums.max() ?? 0)
            case .round:
                guard let n = args.first.flatMap({ evalValue($0).asNumber }) else { return .number(0) }
                let decimals = max(0, min(4, Int(args.count > 1 ? (evalValue(args[1]).asNumber ?? 0) : 0)))
                let factor = pow(10.0, Double(decimals))
                let result = (n * factor).rounded() / factor
                return result.isFinite ? .number(result) : .number(0)
            case .coalesce:
                for arg in args {
                    let r = evalValue(arg)
                    if r.isPresent { return r }
                }
                return .null
            case .concat:
                let joined = args.map { evalValue($0).asFormattedString }.joined()
                return .string(String(joined.prefix(120)))
            case .if:
                guard args.count >= 2 else { return .null }
                if evalValue(args[0]).asBool {
                    return evalValue(args[1])
                }
                return args.count >= 3 ? evalValue(args[2]) : .null
            case .length:
                guard case .bind(let key) = args.first else { return .number(0) }
                if let list = out.checklists[key] { return .number(Double(list.count)) }
                if let arr = out.stringArrays[key] { return .number(Double(arr.count)) }
                if let arr = out.numberArrays[key] { return .number(Double(arr.count)) }
                if let str = out.strings[key] { return .number(Double(str.count)) }
                return .number(0)
            case .countWhere:
                guard case .bind(let key) = args.first, let list = out.checklists[key] else { return .number(0) }
                let targetDone = args.count > 1 ? evalValue(args[1]).asBool : true
                return .number(Double(list.filter { $0.done == targetDone }.count))
            }
        }

        for key in computed.keys.sorted() {
            let value = evalKey(key)
            switch value {
            case .number(let n) where n.isFinite:
                out.numbers[key] = n
            case .string(let s):
                out.strings[key] = s
            case .bool(let b):
                out.strings[key] = b ? "true" : "false"
            case .null, .number:
                break
            }
        }
        return out
    }
}

public extension WidgetSpec {
    /// Returns a snapshot copy with `computed` values resolved for rendering and conditions.
    func resolvedSnapshot(from snapshot: WidgetSnapshot) -> WidgetSnapshot {
        guard let computed, !computed.isEmpty else { return snapshot }
        return WidgetComputedEvaluator.resolve(computed, on: snapshot)
    }
}
