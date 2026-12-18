// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import Runner

struct DatabaseFolderTests {
    @Test
    func createsTheFolderExcludedFromBackup() throws {
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: support)
        }

        try DatabaseFolder.prepare(
            in: support,
            fileManager: .default
        )

        let folder = support.appendingPathComponent(
            DatabaseFolder.name,
            isDirectory: true
        )
        let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }

    @Test
    func preparingTwiceIsFine() throws {
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: support)
        }

        try DatabaseFolder.prepare(
            in: support,
            fileManager: .default
        )
        try DatabaseFolder.prepare(
            in: support,
            fileManager: .default
        )
    }

    @Test
    func failsWhereTheFolderCantBeMade() throws {
        // A file where the folder's parent should be.
        let support = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try Data().write(to: support)
        defer {
            try? FileManager.default.removeItem(at: support)
        }

        #expect(throws: (any Error).self) {
            try DatabaseFolder.prepare(
                in: support,
                fileManager: .default
            )
        }
    }

    @Test
    func preparesTheAppsOwnFolderWithoutAnError() {
        let tracker = RecordingErrorTracker()

        // The real Application Support folder, in the test host.
        DatabaseFolder.prepare(tracker: tracker)

        #expect(tracker.errors.isEmpty)
    }
}
