import Foundation
import Security

/// The device blob holds the MLS keys, so it lives in the Keychain, readable only after first unlock.
enum Keychain {
    private static let service = "chat.buccanet.device"
    private static let account = "state"

    /// A Keychain call that returned something other than success, with its OSStatus.
    struct Failure: LocalizedError {
        let status: OSStatus

        var errorDescription: String? {
            let reason = SecCopyErrorMessageString(status, nil) as String? ?? "status \(status)"
            return "The Keychain did not save the device: \(reason)."
        }
    }

    /// kSecUseDataProtectionKeychain would keep the Mac item in the data protection keychain,
    /// but it needs a team signed build and DEVELOPMENT_TEAM is empty, so it is not set.
    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func load() -> Data? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func save(_ data: Data) throws {
        let update: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(update) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }
}
