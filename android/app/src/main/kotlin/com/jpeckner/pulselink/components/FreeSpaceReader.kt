// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink.components

import android.os.StatFs
import com.jpeckner.pulselink.pigeon.DeviceStorageApi
import java.io.File

/**
 * Answers `availableBytes` (see pigeons/device_storage_api.dart) with the
 * space free on the volume holding the app's database, so the phone can
 * warn before it's too full to save readings.
 *
 * [folder] is any folder on that volume: the app's own files folder, where
 * the database lives too. Pigeon calls this on the main thread; it reads
 * file system metadata only, so it's quick.
 */
class FreeSpaceReader(
    private val folder: File,
    private val tracker: ErrorTracker,
) : DeviceStorageApi {
    override fun availableBytes(): Long? =
        try {
            StatFs(folder.path).availableBytes
        } catch (error: IllegalArgumentException) {
            // StatFs throws this when the system can't read the volume.
            // Dart treats no answer as unknown and keeps its last one.
            tracker.logError(TAG, "Couldn't read the free space", error)
            null
        }

    private companion object {
        const val TAG = "FreeSpaceReader"
    }
}
