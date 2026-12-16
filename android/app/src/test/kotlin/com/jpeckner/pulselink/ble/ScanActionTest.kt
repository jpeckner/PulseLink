// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink.ble

import android.bluetooth.BluetoothAdapter
import android.bluetooth.le.ScanCallback
import com.jpeckner.pulselink.pigeon.BleScanFailureReason
import org.junit.Assert.assertEquals
import org.junit.Test

class ScanActionTest {
    @Test
    fun withoutBluetoothLeTheScanIsUnsupportedWhateverElseHolds() {
        for (permission in PermissionState.entries) {
            for (adapter in AdapterState.entries) {
                assertEquals(
                    ScanAction.Fail(BleScanFailureReason.UNSUPPORTED),
                    ScanAction.of(isSupported = false, permission = permission, adapter = adapter),
                )
            }
        }
    }

    @Test
    fun withoutPermissionItAsksWaitsOrFailsWhateverTheAdapter() {
        val expected =
            mapOf(
                PermissionState.NOT_ASKED to ScanAction.RequestPermission,
                PermissionState.ASKING to ScanAction.Wait,
                PermissionState.REFUSED to ScanAction.Fail(BleScanFailureReason.UNAUTHORIZED),
            )
        for ((permission, action) in expected) {
            for (adapter in AdapterState.entries) {
                assertEquals(
                    "$permission, $adapter",
                    action,
                    ScanAction.of(isSupported = true, permission = permission, adapter = adapter),
                )
            }
        }
    }

    @Test
    fun withPermissionTheAdapterDecides() {
        val expected =
            mapOf(
                AdapterState.ON to ScanAction.Scan,
                AdapterState.OFF to ScanAction.Fail(BleScanFailureReason.POWERED_OFF),
                AdapterState.CHANGING to ScanAction.Wait,
            )
        for ((adapter, action) in expected) {
            assertEquals(
                "$adapter",
                action,
                ScanAction.of(isSupported = true, permission = PermissionState.GRANTED, adapter = adapter),
            )
        }
    }

    @Test
    fun adapterStatesMapFromAndroidsValues() {
        assertEquals(AdapterState.ON, AdapterState.of(BluetoothAdapter.STATE_ON))
        assertEquals(AdapterState.OFF, AdapterState.of(BluetoothAdapter.STATE_OFF))
        assertEquals(AdapterState.CHANGING, AdapterState.of(BluetoothAdapter.STATE_TURNING_ON))
        assertEquals(AdapterState.CHANGING, AdapterState.of(BluetoothAdapter.STATE_TURNING_OFF))
        assertEquals(AdapterState.CHANGING, AdapterState.of(-1))
    }

    @Test
    fun theAdvertisedNameWinsOverTheCachedOne() {
        assertEquals("TICKR", ScanAction.strapName(advertised = "TICKR", cached = "Old name"))
        assertEquals("Old name", ScanAction.strapName(advertised = null, cached = "Old name"))
        assertEquals(null, ScanAction.strapName(advertised = null, cached = null))
    }

    @Test
    fun grantedPermissionsWinWhateverHappenedBefore() {
        for (isAsking in listOf(true, false)) {
            for (wasRefused in listOf(true, false)) {
                assertEquals(
                    PermissionState.GRANTED,
                    PermissionState.of(isGranted = true, isAsking = isAsking, wasRefused = wasRefused),
                )
            }
        }
    }

    @Test
    fun withoutPermissionsAskingComesBeforeARefusal() {
        assertEquals(PermissionState.ASKING, PermissionState.of(isGranted = false, isAsking = true, wasRefused = true))
        assertEquals(PermissionState.REFUSED, PermissionState.of(isGranted = false, isAsking = false, wasRefused = true))
        assertEquals(
            PermissionState.NOT_ASKED,
            PermissionState.of(isGranted = false, isAsking = false, wasRefused = false),
        )
    }

    @Test
    fun onlyAnUnsupportedFeatureFailsTheScan() {
        assertEquals(
            BleScanFailureReason.UNSUPPORTED,
            ScanAction.failureReason(ScanCallback.SCAN_FAILED_FEATURE_UNSUPPORTED),
        )
        for (code in listOf(
            ScanCallback.SCAN_FAILED_ALREADY_STARTED,
            ScanCallback.SCAN_FAILED_APPLICATION_REGISTRATION_FAILED,
            ScanCallback.SCAN_FAILED_INTERNAL_ERROR,
            ScanCallback.SCAN_FAILED_OUT_OF_HARDWARE_RESOURCES,
            ScanCallback.SCAN_FAILED_SCANNING_TOO_FREQUENTLY,
        )) {
            assertEquals(null, ScanAction.failureReason(code))
        }
    }
}
