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
 * What [LeConnection] does once heart-rate notifications have been turned
 * on, or failed to be: the last step of connecting.
 *
 * Pure, so it's unit-tested without a phone.
 */
sealed interface HeartRateNotificationsStep {
    /** Notifications are on: connecting succeeded. */
    data object Connected : HeartRateNotificationsStep

    /** Notifications failed, so connecting fails, for [reason]. */
    data class Fail(val reason: BleConnectFailureReason) : HeartRateNotificationsStep

    /**
     * A late answer, after the attempt ended. It can't happen: the
     * operation is queued once per connection, and an ended attempt's
     * callbacks are dropped before they get here. Ignoring it is the safe
     * choice if one ever did.
     */
    data object Ignore : HeartRateNotificationsStep

    companion object {
        /**
         * [isConnecting] is whether a connection attempt is still waiting
         * for this.
         */
        fun of(
            isSuccess: Boolean,
            isConnecting: Boolean,
        ): HeartRateNotificationsStep =
            when {
                !isConnecting -> Ignore
                isSuccess -> Connected
                else -> Fail(ConnectAction.discoveryFailure(hadError = true))
            }
    }
}

/**
 * What [LeConnection] does once battery-level notifications have been
 * turned on, or failed to be. They're only turned on after connecting, so
 * they never affect it.
 *
 * Pure, so it's unit-tested without a phone.
 */
sealed interface BatteryNotificationsStep {
    /** Notifications are on: later levels arrive as they change. */
    data object On : BatteryNotificationsStep

    /**
     * Notifications failed. The level read after connecting still shows;
     * it just won't update, so this is only noted.
     */
    data object Failed : BatteryNotificationsStep

    companion object {
        fun of(isSuccess: Boolean): BatteryNotificationsStep = if (isSuccess) On else Failed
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
