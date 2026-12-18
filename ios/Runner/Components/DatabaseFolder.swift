// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation

/// The folder holding PulseLink's encrypted database: `database` in the
/// app's Application Support folder, as `pulseLinkDatabasePath` in
/// lib/data/drift/encrypted_database.dart has it. See docs/security.md.
enum DatabaseFolder {
    static let name = "database"

    /// Creates the folder in the app's own Application Support folder, if
    /// it's missing, and keeps it out of iCloud and computer backups.
    /// Reports a failure to `tracker`; the app carries on, and the database
    /// opens the same, only backed up.
    static func prepare(tracker: any ErrorTracker) {
        do {
            let support = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            try prepare(
                in: support,
                fileManager: .default
            )
        } catch {
            tracker.logError(
                message: "Couldn't keep the database out of backups",
                category: "Storage",
                error: error
            )
        }
    }

    /// Creates `name` in `support` and marks it excluded from backup, which
    /// covers everything in it. The key lives in the Keychain, this device
    /// only, so a backed-up copy could never be read: this keeps ciphertext
    /// nobody can use out of the user's backups.
    static func prepare(
        in support: URL,
        fileManager: FileManager
    ) throws {
        var folder = support.appendingPathComponent(name, isDirectory: true)
        try fileManager.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
    }
}
