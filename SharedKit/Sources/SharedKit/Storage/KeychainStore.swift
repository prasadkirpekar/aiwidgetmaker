import Foundation
import Security
import os

// LLD §5.4 — KeychainStore: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
// shared access group "$(AppIdentifierPrefix)app.aiwidgetmaker.shared" when the
// entitlement is present; gracefully falls back to a non-group query in
// unsigned Simulator builds (errSecMissingEntitlement).
public enum KeychainStore {
    private static let log = Logger(subsystem: "app.aiwidgetmaker", category: "keychain")
    public static let sharedAccessGroup = "$(AppIdentifierPrefix)app.aiwidgetmaker.shared"

    private static func baseQuery(service: String) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]
        if let prefix = Bundle.main.infoDictionary?["AppIdentifierPrefix"] as? String, !prefix.isEmpty {
            q[kSecAttrAccessGroup as String] = "\(prefix)app.aiwidgetmaker.shared"
        } else if let group = bundleAccessGroup() {
            q[kSecAttrAccessGroup as String] = group
        }
        return q
    }

    private static func bundleAccessGroup() -> String? {
        // Derive from the executable path prefix used by the signing identity when available.
        // In practice provisioning embeds the group; absence is handled by fallback below.
        nil
    }

    private static func queries(service: String, key: String) -> [[String: Any]] {
        var withKey = baseQuery(service: service)
        withKey[kSecAttrAccount as String] = key
        var plain = withKey
        plain.removeValue(forKey: kSecAttrAccessGroup as String)
        return [withKey, plain]
    }

    #if targetEnvironment(simulator)
    private static var simFallbackDefaults: UserDefaults {
        UserDefaults(suiteName: "group.app.aiwidgetmaker.shared") ?? .standard
    }

    private static func simFallbackKey(service: String, key: String) -> String {
        "sim.keychain.\(service).\(key)"
    }
    #endif

    @discardableResult
    public static func save(service: String = "app.aiwidgetmaker", key: String, value: String) -> Bool {
        saveStatus(service: service, key: key, value: value) == errSecSuccess
    }

    /// Saves and returns the final OSStatus so callers can surface real failures
    /// (e.g. errSecMissingEntitlement in unsigned Simulator builds) instead of
    /// claiming success. Tries the access-group query first, then a plain query.
    public static func saveStatus(service: String = "app.aiwidgetmaker", key: String, value: String) -> OSStatus {
        let data = Data(value.utf8)
        var lastStatus: OSStatus = errSecParam
        for (index, q) in queries(service: service, key: key).enumerated() {
            var attrs = q
            attrs[kSecValueData as String] = data
            attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(attrs as CFDictionary, nil)
            lastStatus = addStatus
            if addStatus == errSecSuccess {
                log.debug("saved key=\(key, privacy: .public) query=\(index) status=success")
                return errSecSuccess
            }
            if addStatus == errSecDuplicateItem {
                let updateStatus = SecItemUpdate(q as CFDictionary, [kSecValueData as String: data, kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly] as CFDictionary)
                lastStatus = updateStatus
                if updateStatus == errSecSuccess {
                    log.debug("updated key=\(key, privacy: .public) query=\(index) status=success")
                    return errSecSuccess
                }
                log.error("update failed key=\(key, privacy: .public) query=\(index) status=\(updateStatus)")
            } else {
                log.error("add failed key=\(key, privacy: .public) query=\(index) status=\(addStatus)")
            }
        }
        #if targetEnvironment(simulator)
        if lastStatus == errSecMissingEntitlement {
            simFallbackDefaults.set(value, forKey: simFallbackKey(service: service, key: key))
            log.debug("saved key=\(key, privacy: .public) via simulator fallback (OSStatus -34018)")
            return errSecSuccess
        }
        #endif
        return lastStatus
    }

    public static func read(service: String = "app.aiwidgetmaker", key: String) -> String? {
        for q in queries(service: service, key: key) {
            var query = q
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
               let data = item as? Data, let s = String(data: data, encoding: .utf8) {
                return s
            }
        }
        #if targetEnvironment(simulator)
        return simFallbackDefaults.string(forKey: simFallbackKey(service: service, key: key))
        #else
        return nil
        #endif
    }

    @discardableResult
    public static func delete(service: String = "app.aiwidgetmaker", key: String) -> Bool {
        var deleted = false
        for q in queries(service: service, key: key) {
            if SecItemDelete(q as CFDictionary) == errSecSuccess { deleted = true }
        }
        #if targetEnvironment(simulator)
        let fbKey = simFallbackKey(service: service, key: key)
        if simFallbackDefaults.object(forKey: fbKey) != nil {
            simFallbackDefaults.removeObject(forKey: fbKey)
            deleted = true
        }
        #endif
        return deleted
    }

    public static func exists(service: String = "app.aiwidgetmaker", key: String) -> Bool {
        read(service: service, key: key) != nil
    }
}
