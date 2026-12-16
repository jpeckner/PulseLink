// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink.ble

import android.bluetooth.BluetoothGattCharacteristic
import com.jpeckner.pulselink.pigeon.BleConnectFailureReason
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.UUID

private const val NOTIFY = BluetoothGattCharacteristic.PROPERTY_NOTIFY
private const val READ = BluetoothGattCharacteristic.PROPERTY_READ
private val OTHER_CHARACTERISTIC: UUID = UUID.fromString("00002a00-0000-1000-8000-00805f9b34fb")

class StrapCharacteristicTest {
    @Test
    fun recognizesTheCharacteristicsTheAppReads() {
        assertEquals(
            StrapCharacteristic.HEART_RATE_MEASUREMENT,
            StrapCharacteristic.of(StrapUuids.HEART_RATE_MEASUREMENT),
        )
        assertEquals(StrapCharacteristic.BATTERY_LEVEL, StrapCharacteristic.of(StrapUuids.BATTERY_LEVEL))
    }

    @Test
    fun anyOtherUuidIsOther() {
        for (uuid in listOf(OTHER_CHARACTERISTIC, StrapUuids.HEART_RATE_SERVICE, StrapUuids.BATTERY_SERVICE)) {
            assertEquals(StrapCharacteristic.OTHER, StrapCharacteristic.of(uuid))
        }
    }
}

class DiscoveryStepTest {
    @Test
    fun aMeasurementThatNotifiesTurnsNotificationsOn() {
        assertEquals(
            DiscoveryStep.EnableNotifications,
            DiscoveryStep.of(hadError = false, measurementProperties = NOTIFY or READ),
        )
    }

    @Test
    fun aGattErrorFailsAsUnreachableWhateverTheStrapHas() {
        for (properties in listOf(NOTIFY, READ, null)) {
            assertEquals(
                DiscoveryStep.Fail(BleConnectFailureReason.UNREACHABLE),
                DiscoveryStep.of(hadError = true, measurementProperties = properties),
            )
        }
    }

    @Test
    fun noMeasurementFailsAsNotAHeartRateStrap() {
        assertEquals(
            DiscoveryStep.Fail(BleConnectFailureReason.NOT_AHEART_RATE_STRAP),
            DiscoveryStep.of(hadError = false, measurementProperties = null),
        )
    }

    @Test
    fun aMeasurementThatDoesNotNotifyFailsAsNotAHeartRateStrap() {
        assertEquals(
            DiscoveryStep.Fail(BleConnectFailureReason.NOT_AHEART_RATE_STRAP),
            DiscoveryStep.of(hadError = false, measurementProperties = READ),
        )
    }
}

class NotificationsStepTest {
    @Test
    fun heartRateNotificationsOnWhileConnectingConnects() {
        assertEquals(
            NotificationsStep.Connected,
            NotificationsStep.of(StrapCharacteristic.HEART_RATE_MEASUREMENT, isSuccess = true, isConnecting = true),
        )
    }

    @Test
    fun heartRateNotificationsFailingWhileConnectingFailsAsUnreachable() {
        assertEquals(
            NotificationsStep.Fail(BleConnectFailureReason.UNREACHABLE),
            NotificationsStep.of(StrapCharacteristic.HEART_RATE_MEASUREMENT, isSuccess = false, isConnecting = true),
        )
    }

    @Test
    fun aHeartRateAnswerAfterTheAttemptEndedIsIgnored() {
        for (isSuccess in listOf(true, false)) {
            assertEquals(
                NotificationsStep.Ignore,
                NotificationsStep.of(StrapCharacteristic.HEART_RATE_MEASUREMENT, isSuccess, isConnecting = false),
            )
        }
    }

    @Test
    fun batteryNotificationsFailingIsOnlyNotedAndNeverAffectsConnecting() {
        for (isConnecting in listOf(true, false)) {
            assertEquals(
                NotificationsStep.BatteryNotificationsFailed,
                NotificationsStep.of(StrapCharacteristic.BATTERY_LEVEL, isSuccess = false, isConnecting = isConnecting),
            )
            assertEquals(
                NotificationsStep.Ignore,
                NotificationsStep.of(StrapCharacteristic.BATTERY_LEVEL, isSuccess = true, isConnecting = isConnecting),
            )
        }
    }

    @Test
    fun anotherCharacteristicIsIgnoredWhateverHappened() {
        for (isSuccess in listOf(true, false)) {
            for (isConnecting in listOf(true, false)) {
                assertEquals(
                    NotificationsStep.Ignore,
                    NotificationsStep.of(StrapCharacteristic.OTHER, isSuccess, isConnecting),
                )
            }
        }
    }
}

class StrapValueTest {
    @Test
    fun aMeasurementPassesItsBytesThroughUntouched() {
        val bytes = byteArrayOf(0x16, 72, 0x10, 0x03)

        val value = StrapValue.of(StrapCharacteristic.HEART_RATE_MEASUREMENT, bytes, isConnecting = false)

        assertTrue(value is StrapValue.HeartRate)
        assertArrayEquals(bytes, (value as StrapValue.HeartRate).bytes)
    }

    @Test
    fun aBatteryLevelBecomesItsPercentage() {
        assertEquals(
            StrapValue.BatteryLevel(85),
            StrapValue.of(StrapCharacteristic.BATTERY_LEVEL, byteArrayOf(85), isConnecting = false),
        )
    }

    @Test
    fun anEmptyBatteryLevelIsIgnored() {
        assertEquals(
            StrapValue.Ignore,
            StrapValue.of(StrapCharacteristic.BATTERY_LEVEL, byteArrayOf(), isConnecting = false),
        )
    }

    @Test
    fun valuesWhileStillConnectingAreIgnored() {
        for (characteristic in listOf(StrapCharacteristic.HEART_RATE_MEASUREMENT, StrapCharacteristic.BATTERY_LEVEL)) {
            assertEquals(
                StrapValue.Ignore,
                StrapValue.of(characteristic, byteArrayOf(0, 72), isConnecting = true),
            )
        }
    }

    @Test
    fun anotherCharacteristicIsIgnored() {
        assertEquals(
            StrapValue.Ignore,
            StrapValue.of(StrapCharacteristic.OTHER, byteArrayOf(1), isConnecting = false),
        )
    }
}
