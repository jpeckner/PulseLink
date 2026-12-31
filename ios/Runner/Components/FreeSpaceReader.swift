// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation

/// Answers `availableBytes` (see pigeons/device_storage_api.dart) with the
/// space free on the volume holding the app's database, so the phone can
/// warn before it's too full to save readings.
final class FreeSpaceReader {
    private let tracker: any ErrorTracker
    private let folder: URL

    /// `folder` is any folder on the volume to measure: the app's home
    /// folder, which holds the database, unless a test passes another.
    init(
        tracker: any ErrorTracker,
        folder: URL = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    ) {
        self.tracker = tracker
        self.folder = folder
    }
}

extension FreeSpaceReader: DeviceStorageApi {
    /// The space free for saving what the user asked for, counting what
    /// the system would clear for it, such as caches; nil, reported to the
    /// tracker, if the system couldn't say. Reads file system metadata
    /// only, so it's quick enough for the main thread, where Pigeon calls
    /// it.
    func availableBytes() throws -> Int64? {
        do {
            let values = try folder.resourceValues(
                forKeys: [.volumeAvailableCapacityForImportantUsageKey]
            )
            return values.volumeAvailableCapacityForImportantUsage
        } catch {
            tracker.logError(
                message: "Couldn't read the free space",
                category: "Storage",
                error: error
            )
            return nil
        }
    }
}
