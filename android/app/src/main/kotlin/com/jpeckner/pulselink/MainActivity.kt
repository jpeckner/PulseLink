// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink

import com.jpeckner.pulselink.ble.BleStrapLink
import com.jpeckner.pulselink.ble.BleStrapScanner
import com.jpeckner.pulselink.components.AppSettingsOpener
import com.jpeckner.pulselink.components.ErrorTracker
import com.jpeckner.pulselink.components.FreeSpaceReader
import com.jpeckner.pulselink.components.LogcatTracker
import com.jpeckner.pulselink.pigeon.AppSettingsApi
import com.jpeckner.pulselink.pigeon.BleConnectionApi
import com.jpeckner.pulselink.pigeon.DeviceStorageApi
import com.jpeckner.pulselink.pigeon.ScanForHeartRateStrapsStreamHandler
import com.jpeckner.pulselink.pigeon.StrapEventsStreamHandler
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    /** The app's only error tracker: everything that reports errors gets this one. */
    private val tracker: ErrorTracker = LogcatTracker()

    /** Created with the engine; null before that and after it goes. */
    private var strapScanner: BleStrapScanner? = null
    private var strapLink: BleStrapLink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // The channels keep these for as long as the engine runs.
        val scanner = BleStrapScanner(this, tracker)
        strapScanner = scanner
        ScanForHeartRateStrapsStreamHandler.register(messenger, scanner)
        // The application context, since the connection may outlive this
        // activity once streaming continues in the background.
        val link = BleStrapLink(applicationContext, tracker)
        strapLink = link
        StrapEventsStreamHandler.register(messenger, link)
        BleConnectionApi.setUp(messenger, link)
        AppSettingsApi.setUp(messenger, AppSettingsOpener(this, tracker))
        DeviceStorageApi.setUp(messenger, FreeSpaceReader(filesDir, tracker))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // Dart is going, so nothing will stop the scan or disconnect the
        // strap; both are let go of here.
        strapScanner?.close()
        strapScanner = null
        strapLink?.close()
        strapLink = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        strapScanner?.onRequestPermissionsResult(requestCode, grantResults)
    }

    override fun onResume() {
        super.onResume()
        strapScanner?.onResume()
    }
}
