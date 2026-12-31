// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import Runner

struct FreeSpaceReaderTests {
    @Test
    func readsTheFreeSpaceOfTheAppsVolume() throws {
        let tracker = RecordingErrorTracker()
        let reader = FreeSpaceReader(tracker: tracker)

        let bytes = try #require(try reader.availableBytes())

        #expect(bytes > 0)
        #expect(tracker.errors.isEmpty)
    }

    @Test
    func reportsAFolderItCantRead() throws {
        let tracker = RecordingErrorTracker()
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let reader = FreeSpaceReader(
            tracker: tracker,
            folder: missing
        )

        #expect(try reader.availableBytes() == nil)
        #expect(tracker.errors.map(\.message) == ["Couldn't read the free space"])
    }
}
