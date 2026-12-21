import Foundation
import CoreFoundation

/// Validates the schema version before decoding. Schema v2 is intentionally strict;
/// old specs are not silently treated as current specs.
public enum WidgetSpecMigrator {
    public static let currentVersion = 2

    public static func migrateJSON(_ data: Data) throws -> Data {
        guard var object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ValidationError.invalidNodeParameter("WidgetSpec must be a JSON object")
        }

        guard let rawVersion = object["schemaVersion"] else {
            throw ValidationError.invalidNodeParameter("schemaVersion is required")
        }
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

    public static func decode(_ data: Data, using decoder: JSONDecoder = JSONDecoder()) throws -> WidgetSpec {
        try decoder.decode(WidgetSpec.self, from: migrateJSON(data))
    }
}
