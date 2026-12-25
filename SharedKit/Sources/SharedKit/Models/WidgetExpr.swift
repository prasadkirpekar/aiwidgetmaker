import Foundation

public enum WidgetExprOp: String, Codable, Sendable, CaseIterable {
    case add, sub, mul, div, min, max, abs, round
    case concat, plural, coalesce, `if`
    case length, countDone
    case eq, gte, lte, and, or, not, exists
    case daysUntil
}

public indirect enum WidgetExpr: Codable, Equatable, Sendable {
    case number(Double)
    case string(String)
    case bool(Bool)
    case null
    case ref(String)
    case op(WidgetExprOp, [WidgetExpr])

    private enum CodingKeys: String, CodingKey {
        case ref, op, args
    }

    public init(from decoder: Decoder) throws {
        if let keyed = try? decoder.container(keyedBy: CodingKeys.self) {
            if let refKey = try keyed.decodeIfPresent(String.self, forKey: .ref) {
                self = .ref(refKey)
                return
            }
            if let opVal = try keyed.decodeIfPresent(WidgetExprOp.self, forKey: .op) {
                let args = try keyed.decode([WidgetExpr].self, forKey: .args)
                self = .op(opVal, args)
                return
            }
        }
        let single = try decoder.singleValueContainer()
        if single.decodeNil() {
            self = .null
        } else if let b = try? single.decode(Bool.self) {
            self = .bool(b)
        } else if let n = try? single.decode(Double.self) {
            self = .number(n == 0 ? 0 : n)
        } else if let s = try? single.decode(String.self) {
            self = .string(s)
        } else {
            throw DecodingError.dataCorruptedError(
                in: single,
                debugDescription: "Invalid WidgetExpr operand"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .number(let n):
            var c = encoder.singleValueContainer()
            try c.encode(n == 0 ? 0 : n)
        case .string(let s):
            var c = encoder.singleValueContainer()
            try c.encode(s)
        case .bool(let b):
            var c = encoder.singleValueContainer()
            try c.encode(b)
        case .null:
            var c = encoder.singleValueContainer()
            try c.encodeNil()
        case .ref(let key):
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(key, forKey: .ref)
        case .op(let op, let args):
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(op, forKey: .op)
            try c.encode(args, forKey: .args)
        }
    }

    public static func == (lhs: WidgetExpr, rhs: WidgetExpr) -> Bool {
        switch (lhs, rhs) {
        case (.number(let a), .number(let b)): return a == b
        case (.string(let a), .string(let b)): return a == b
        case (.bool(let a), .bool(let b)): return a == b
        case (.null, .null): return true
        case (.ref(let a), .ref(let b)): return a == b
        case (.op(let ao, let aa), .op(let bo, let ba)): return ao == bo && aa == ba
        default: return false
        }
    }
}

public struct WidgetDerivedDecl: Codable, Equatable, Sendable {
    public var key: String
    public var expr: WidgetExpr

    public init(key: String, expr: WidgetExpr) {
        self.key = key
        self.expr = expr
    }
}
