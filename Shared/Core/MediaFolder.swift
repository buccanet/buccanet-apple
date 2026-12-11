import Foundation

/// Where the core keeps the bytes of attachments and the older pages of each room's history: a
/// folder of the app's own in Application Support. Backups leave it out: the device's keys stay
/// on this device alone, so a restored copy would have no device to read it with.
enum MediaFolder {
    static func url() throws -> URL {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        // A test device keeps its media apart from the person's (Keychain.testName).
        var folder = support.appendingPathComponent(Keychain.testName.map { "Media-\($0)" } ?? "Media", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        return folder
    }

    /// Erases the folder with the device, as deleting the device erases its Keychain items.
    static func erase() {
        guard let folder = try? url() else { return }
        try? FileManager.default.removeItem(at: folder)
    }
}
