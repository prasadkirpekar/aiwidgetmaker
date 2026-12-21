import Foundation
import CoreFoundation

/// Normalizes legacy widget JSON before decoding it into the current schema.
/// Specs without a version predate the version field and are treated as v1.
/// Explicit unknown versions fail closed until a real migration is provided.
public enum WidgetSpecMigrator {
    public static let currentVersion = 1

    public static func migrateJSON(_ data: Data) throws -> Data {
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ValidationError.invalidNodeParameter("WidgetSpec must be a JSON object")
        }

        if let rawVersion = object["schemaVersion"] {
            guard let number = rawVersion as? NSNumber,
                  CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue.isFinite,
                  number.doubleValue == Double(number.intValue) else {
                throw ValidationError.invalidNodeParameter("schemaVersion must be an integer")
            }
            let version = number.intValue
            guard version == currentVersion else {
                throw ValidationError.unsupportedSchema(version)
            }
            return data
        }

        object["schemaVersion"] = currentVersion
        return try JSONSerialization.data(withJSONObject: object)
    }

    public static func decode(_ data: Data, using decoder: JSONDecoder = JSONDecoder()) throws -> WidgetSpec {
        try decoder.decode(WidgetSpec.self, from: migrateJSON(data))
    }
}
