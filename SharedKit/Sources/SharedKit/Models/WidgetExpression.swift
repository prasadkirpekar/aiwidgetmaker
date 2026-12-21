import Foundation

/// A small, non-executable condition language for layout visibility.
/// Expressions only read the widget snapshot and cannot call code or access the network.
public indirect enum WidgetExpression: Equatable, Sendable {
    case exists(key: String)
    case stringEquals(key: String, value: String)
    case numberAtLeast(key: String, value: Double)
    case numberAtMost(key: String, value: Double)
    case allOf([WidgetExpression])
    case anyOf([WidgetExpression])
    case not(WidgetExpression)

    public func evaluate(in snapshot: WidgetSnapshot) -> Bool {
        switch self {
        case .exists(let key):
            return snapshot.strings[key] != nil || snapshot.numbers[key] != nil ||
                snapshot.stringArrays[key] != nil || snapshot.numberArrays[key] != nil ||
                snapshot.timestamps[key] != nil || snapshot.checklists[key] != nil
        case .stringEquals(let key, let value):
            return snapshot.strings[key] == value
        case .numberAtLeast(let key, let value):
            guard let actual = snapshot.numbers[key] else { return false }
            return actual.isFinite && actual >= value
        case .numberAtMost(let key, let value):
            guard let actual = snapshot.numbers[key] else { return false }
            return actual.isFinite && actual <= value
        case .allOf(let expressions):
            return !expressions.isEmpty && expressions.allSatisfy { $0.evaluate(in: snapshot) }
        case .anyOf(let expressions):
            return expressions.contains { $0.evaluate(in: snapshot) }
        case .not(let expression):
            return !expression.evaluate(in: snapshot)
        }
    }
}

extension WidgetExpression: Codable {
    private enum CodingKeys: String, CodingKey { case op, key, value, conditions, condition }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let operation = try container.decode(String.self, forKey: .op)
        switch operation {
        case "exists":
            self = .exists(key: try container.decode(String.self, forKey: .key))
        case "stringEquals":
            self = .stringEquals(
                key: try container.decode(String.self, forKey: .key),
                value: try container.decode(String.self, forKey: .value)
            )
        case "numberAtLeast":
            self = .numberAtLeast(
                key: try container.decode(String.self, forKey: .key),
                value: try container.decode(Double.self, forKey: .value)
            )
        case "numberAtMost":
            self = .numberAtMost(
                key: try container.decode(String.self, forKey: .key),
                value: try container.decode(Double.self, forKey: .value)
            )
        case "allOf":
            self = .allOf(try container.decode([WidgetExpression].self, forKey: .conditions))
        case "anyOf":
            self = .anyOf(try container.decode([WidgetExpression].self, forKey: .conditions))
        case "not":
            self = .not(try container.decode(WidgetExpression.self, forKey: .condition))
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .op,
                in: container,
                debugDescription: "Unknown WidgetExpression op '\(operation)'"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .exists(let key):
            try container.encode("exists", forKey: .op)
            try container.encode(key, forKey: .key)
        case .stringEquals(let key, let value):
            try container.encode("stringEquals", forKey: .op)
            try container.encode(key, forKey: .key)
            try container.encode(value, forKey: .value)
        case .numberAtLeast(let key, let value):
            try container.encode("numberAtLeast", forKey: .op)
            try container.encode(key, forKey: .key)
            try container.encode(value, forKey: .value)
        case .numberAtMost(let key, let value):
            try container.encode("numberAtMost", forKey: .op)
            try container.encode(key, forKey: .key)
            try container.encode(value, forKey: .value)
        case .allOf(let conditions):
            try container.encode("allOf", forKey: .op)
            try container.encode(conditions, forKey: .conditions)
        case .anyOf(let conditions):
            try container.encode("anyOf", forKey: .op)
            try container.encode(conditions, forKey: .conditions)
        case .not(let condition):
            try container.encode("not", forKey: .op)
            try container.encode(condition, forKey: .condition)
        }
    }
}
