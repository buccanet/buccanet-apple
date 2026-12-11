import Foundation
import Security

/// The device blob holds the MLS keys, so it lives in the Keychain, readable only after first unlock.
enum Keychain {
    /// Test runs keep their devices under a service of their own, so no test reads, writes or
    /// deletes the person's device: UI tests launch the app with BUCCANET_TEST_KEYCHAIN=1, and
    /// unit tests run inside the app as an XCTest host. Another value names a test device of its
    /// own, so several test runs on one Mac keep apart.
    private static let service: String = {
        let environment = ProcessInfo.processInfo.environment
        switch environment["BUCCANET_TEST_KEYCHAIN"] {
        case "1"?: return testService
        case let name? where !name.isEmpty: return "\(testService).\(name)"
        default: return environment["XCTestConfigurationFilePath"] != nil ? testService : "chat.buccanet.device"
        }
    }()
    static let testService = "chat.buccanet.device.uitest"
    /// The name a test run keeps its device under, and its media folder; nil for the person's device.
    static var testName: String? {
        service == "chat.buccanet.device" ? nil : service
    }
    private static let account = "state"
    private static let archivePrefix = "archived-"
    /// Archived blobs kept, the newest first, as the web app keeps them.
    private static let archivesKept = 3

    /// A Keychain call that returned something other than success, with its OSStatus.
    struct Failure: LocalizedError {
        let status: OSStatus
        /// What the Keychain refused: save or erase.
        var action = "save"

        var errorDescription: String? {
            let reason = SecCopyErrorMessageString(status, nil) as String? ?? "status \(status)"
            return "The Keychain did not \(action) the device: \(reason)."
        }
    }

    /// The Mac item stays in the login keychain, where the devices saved by earlier builds live;
    /// kSecUseDataProtectionKeychain would move new items to the data protection keychain and
    /// leave those devices behind.
    private static func query(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    /// A test run that asks for a fresh device (BUCCANET_TEST_FRESH=1) starts with the test
    /// service empty. It never applies to the person's own service.
    static func prepareForTests() {
        guard testName != nil, ProcessInfo.processInfo.environment["BUCCANET_TEST_FRESH"] == "1" else { return }
        SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
        MediaFolder.erase()
    }

    static func load() -> Data? {
        var lookup = query(account)
        lookup[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func save(_ data: Data) throws {
        try save(data, account: account)
    }

    /// Erases every item of the service: the device blob and the archives of earlier devices.
    /// A deleted device leaves no keys behind on this device.
    static func eraseAll() throws {
        let status = SecItemDelete([kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service] as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status, action: "erase") }
    }

    /// Sets the device blob aside under an archive account and drops the oldest archives, so the
    /// keys of a device the relay forgot stay on this device while a new one starts.
    static func archive() throws {
        guard let data = load() else { return }
        try save(data, account: "\(archivePrefix)\(Int(Date().timeIntervalSince1970 * 1000))")
        SecItemDelete(query(account) as CFDictionary)
        for surplus in archives().dropFirst(archivesKept) {
            SecItemDelete(query(surplus) as CFDictionary)
        }
    }

    private static func save(_ data: Data, account: String) throws {
        let update: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(query(account) as CFDictionary, update as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query(account).merging(update) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    /// The archive accounts, the newest first.
    private static func archives() -> [String] {
        let lookup: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true,
        ]
        var items: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &items) == errSecSuccess, let found = items as? [[String: Any]] else { return [] }
        let accounts = found.compactMap { $0[kSecAttrAccount as String] as? String }.filter { $0.hasPrefix(archivePrefix) }
        return accounts.sorted { (Int($0.dropFirst(archivePrefix.count)) ?? 0) > (Int($1.dropFirst(archivePrefix.count)) ?? 0) }
    }
}
