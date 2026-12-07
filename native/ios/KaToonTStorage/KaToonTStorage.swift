import Foundation

/// Backup exclusion for project data (ADR-007). Called from the Godot iOS
/// plugin glue as the engine singleton "KaToonTStorage".
/// No networking, no third-party code.
@objc public final class KaToonTStorage: NSObject {

    /// Marks a file or folder as excluded from iCloud and device backups.
    @objc public static func excludeFromBackup(path: String) -> Bool {
        var url = URL(fileURLWithPath: path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
            try url.setResourceValues(values)
            return isExcludedFromBackup(path: path)
        } catch {
            return false
        }
    }

    /// Re-reads the flag so the app can verify it after every write.
    @objc public static func isExcludedFromBackup(path: String) -> Bool {
        let url = URL(fileURLWithPath: path)
        let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey])
        return values?.isExcludedFromBackup ?? false
    }
}
