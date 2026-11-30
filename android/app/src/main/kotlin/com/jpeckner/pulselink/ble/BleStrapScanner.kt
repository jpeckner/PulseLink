// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink.ble

import android.app.Activity
import com.jpeckner.pulselink.components.ErrorTracker
import com.jpeckner.pulselink.pigeon.BleScanEvent
import com.jpeckner.pulselink.pigeon.PigeonEventSink
import com.jpeckner.pulselink.pigeon.ScanForHeartRateStrapsStreamHandler

/**
 * Scans for heart-rate straps while Dart listens to `scanForHeartRateStraps`
 * (see pigeons/ble_api.dart), and stops when Dart cancels. Hands each call to
 * [LeScan]. Flutter calls stream handlers on the main thread, which is where
 * LeScan expects to be called.
 *
 * [activity] shows the permission dialog; MainActivity forwards its result,
 * and its resumes, here.
 */
class BleStrapScanner(
    activity: Activity,
    tracker: ErrorTracker,
) : ScanForHeartRateStrapsStreamHandler() {
    private val scan = LeScan(activity, tracker)

    override fun onListen(
        p0: Any?,
        sink: PigeonEventSink<BleScanEvent>,
    ) {
        scan.start(sink)
    }

    override fun onCancel(p0: Any?) {
        scan.stop()
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ) {
        scan.onRequestPermissionsResult(requestCode, grantResults)
    }

    fun onResume() {
        scan.onResume()
    }

    /**
     * Stops scanning when the Flutter engine goes, which doesn't cancel the
     * stream by itself. MainActivity calls it.
     */
    fun close() {
        scan.stop()
    }
}
