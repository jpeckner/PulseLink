// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

package com.jpeckner.pulselink.ble

import com.jpeckner.pulselink.pigeon.BleConnectFailureReason
import java.util.UUID

/**
 * The strap's characteristics that [LeConnection] reads, so each decision
 * about one lists every case, and a new one is a compile error until it's
 * handled. Android's counterpart of iOS's StrapCharacteristic.
 */
enum class StrapCharacteristic {
    HEART_RATE_MEASUREMENT,
    BATTERY_LEVEL,

    /** Any other characteristic, which the app doesn't use. */
    OTHER,
    ;

    companion object {
        fun of(uuid: UUID): StrapCharacteristic =
            when (uuid) {
                StrapUuids.HEART_RATE_MEASUREMENT -> HEART_RATE_MEASUREMENT
                StrapUuids.BATTERY_LEVEL -> BATTERY_LEVEL
                // A UUID can't list its values.
                else -> OTHER
            }
    }
}

/**
 * What [LeConnection] does once the strap's services are discovered.
 *
 * Pure, so it's unit-tested without a phone.
 */
sealed interface DiscoveryStep {
    /** The strap has heart-rate notifications: turn them on. */
    data object EnableNotifications : DiscoveryStep

    /** Connecting fails, for [reason]. */
    data class Fail(val reason: BleConnectFailureReason) : DiscoveryStep

    companion object {
        /**
         * [measurementProperties] are the Heart Rate Measurement
         * characteristic's, or null if the strap doesn't have it.
         */
        fun of(
            hadError: Boolean,
            measurementProperties: Int?,
        ): DiscoveryStep =
            if (!hadError && measurementProperties != null && ConnectAction.canNotify(measurementProperties)) {
                EnableNotifications
            } else {
                Fail(ConnectAction.discoveryFailure(hadError))
            }
    }
}

/**
 * What [LeConnection] does once a characteristic's notifications have been
 * turned on, or failed to be.
 *
 * Pure, so it's unit-tested without a phone.
 */
sealed interface NotificationsStep {
    /** Heart-rate notifications are on: connecting succeeded. */
    data object Connected : NotificationsStep

    /** Heart-rate notifications failed, so connecting fails, for [reason]. */
    data class Fail(val reason: BleConnectFailureReason) : NotificationsStep

    /**
     * Battery notifications failed. The level read after connecting still
     * shows; it just won't update, so this is only noted. Battery
     * notifications are only turned on after connecting, so they never
     * affect it.
     */
    data object BatteryNotificationsFailed : NotificationsStep

    /** Nothing to do. */
    data object Ignore : NotificationsStep

    companion object {
        /**
         * [isConnecting] is whether a connection attempt is still waiting
         * for this.
         */
        fun of(
            characteristic: StrapCharacteristic,
            isSuccess: Boolean,
            isConnecting: Boolean,
        ): NotificationsStep =
            when (characteristic) {
                StrapCharacteristic.HEART_RATE_MEASUREMENT ->
                    when {
                        // A late answer, after the attempt ended.
                        !isConnecting -> Ignore
                        isSuccess -> Connected
                        else -> Fail(ConnectAction.discoveryFailure(hadError = true))
                    }
                StrapCharacteristic.BATTERY_LEVEL -> if (isSuccess) Ignore else BatteryNotificationsFailed
                // LeConnection turns on no others' notifications.
                StrapCharacteristic.OTHER -> Ignore
            }
    }
}

/**
 * What a characteristic's value, read or notified, means for Dart.
 *
 * Pure, so it's unit-tested without a phone.
 */
sealed interface StrapValue {
    /** A Heart Rate Measurement, passed to Dart as raw bytes to parse. */
    class HeartRate(val bytes: ByteArray) : StrapValue

    /** The battery level, from 0 to 100. */
    data class BatteryLevel(val percent: Int) : StrapValue

    /** Not sent to Dart. */
    data object Ignore : StrapValue

    companion object {
        /**
         * Values that arrive while still connecting don't count, as on
         * iOS: connecting finishes first.
         */
        fun of(
            characteristic: StrapCharacteristic,
            value: ByteArray,
            isConnecting: Boolean,
        ): StrapValue {
            if (isConnecting) {
                return Ignore
            }
            return when (characteristic) {
                StrapCharacteristic.HEART_RATE_MEASUREMENT -> HeartRate(value)
                StrapCharacteristic.BATTERY_LEVEL -> BatteryValue.percent(value)?.let { BatteryLevel(it) } ?: Ignore
                StrapCharacteristic.OTHER -> Ignore
            }
        }
    }
}
