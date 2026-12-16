// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import CoreBluetooth

/// What a connection attempt does in each Bluetooth state.
enum ConnectAction: Equatable {
    /// Bluetooth is ready: connect.
    case connect
    /// Bluetooth can't be used, for this reason.
    case fail(BleConnectFailureReason)
    /// Bluetooth is about to change state; the change will say what to do.
    case wait
    /// Bluetooth is restarting. iOS drops every connection without calling
    /// the disconnect callback, and the strap it gave before is no longer
    /// valid. The state it settles in says what to do next.
    case reset

    init(state: CBManagerState) {
        switch state {
        case .poweredOn:
            self = .connect

        case .poweredOff:
            self = .fail(.poweredOff)

        case .unauthorized:
            self = .fail(.unauthorized)

        case .unsupported:
            self = .fail(.unsupported)

        case .unknown:
            self = .wait

        case .resetting:
            self = .reset

        @unknown default:
            // Swift requires this for an enum Apple may add cases to. A state
            // added in a later iOS can't be acted on, so wait for the next one.
            self = .wait
        }
    }

    /// Whether a strap that's connected in this state has been dropped, with
    /// no disconnect callback to say so.
    var dropsConnection: Bool {
        switch self {
        case .connect,
             .wait:
            false

        case .fail,
             .reset:
            true
        }
    }
}

/// What `StrapConnection` does when Bluetooth's state changes.
enum BluetoothStateStep: Equatable {
    /// Ask iOS for the strap and connect to it.
    case startConnecting
    /// End the attempt in progress, for this reason.
    case fail(BleConnectFailureReason)
    /// Let go of the strap iOS gave, which is no longer valid. The attempt
    /// starts over once Bluetooth is back, still bounded by its timeout.
    case forgetStrap
    /// The connected strap was dropped with no disconnect callback: let go
    /// of it and tell Dart.
    case reportDrop
    /// Nothing to do.
    case nothing

    /// `isConnecting` is whether an attempt is in progress, and `hasStrap`
    /// whether iOS has given a strap for it, or one is connected.
    init(
        action: ConnectAction,
        isConnecting: Bool,
        hasStrap: Bool
    ) {
        guard isConnecting else {
            self = action.dropsConnection && hasStrap ? .reportDrop : .nothing
            return
        }

        switch action {
        case .connect:
            // A strap already given is being connected to.
            self = hasStrap ? .nothing : .startConnecting

        case .fail(let reason):
            self = .fail(reason)

        case .wait:
            self = .nothing

        case .reset:
            self = .forgetStrap
        }
    }
}

/// What `StrapConnection` does when its strap disconnects.
enum DisconnectStep: Equatable {
    /// A strap it already let go of: nothing to report.
    case ignore
    /// It dropped while connecting, so the attempt fails as unreachable.
    case failConnecting
    /// It dropped after connecting: tell Dart.
    case reportDrop

    init(
        isCurrentStrap: Bool,
        isConnecting: Bool
    ) {
        if !isCurrentStrap {
            self = .ignore
        } else if isConnecting {
            self = .failConnecting
        } else {
            self = .reportDrop
        }
    }
}

/// The strap's characteristics that `StrapConnection` reads.
enum StrapCharacteristic: Equatable {
    case heartRateMeasurement
    case batteryLevel
    case other

    static let heartRateMeasurementId = CBUUID(string: "2A37")
    static let batteryLevelId = CBUUID(string: "2A19")

    /// From the characteristic's `uuidString`.
    init(id: String) {
        switch id {
        case Self.heartRateMeasurementId.uuidString:
            self = .heartRateMeasurement

        case Self.batteryLevelId.uuidString:
            self = .batteryLevel

        // A String can't list its cases. Any other characteristic is one
        // the app doesn't use.
        // swiftlint:disable:next no_catch_all_cases
        default:
            self = .other
        }
    }
}

/// What `StrapConnection` does once a characteristic's notifications are
/// turned on, or fail to be.
enum NotificationsStep: Equatable {
    /// Heart-rate notifications are on: connecting succeeded.
    case connected
    /// Heart-rate notifications failed, so connecting fails, for this
    /// reason.
    case fail(BleConnectFailureReason)
    /// Another characteristic's, such as the battery level's, which never
    /// affects connecting.
    case ignore

    init(
        characteristic: StrapCharacteristic,
        hadError: Bool,
        isNotifying: Bool
    ) {
        switch characteristic {
        case .heartRateMeasurement:
            self = !hadError && isNotifying
                ? .connected
                : .fail(StrapConnection.discoveryFailure(hadError: hadError))

        case .batteryLevel,
             .other:
            self = .ignore
        }
    }
}

/// What a characteristic's value, read or notified, means for Dart.
enum StrapValue: Equatable {
    /// A Heart Rate Measurement, passed to Dart as raw bytes to parse.
    case heartRate(Data)
    /// The battery level, which Dart checks is a percentage.
    case batteryLevel(Int)
    /// Not sent to Dart.
    case ignore

    /// Values that arrive while still connecting don't count: connecting
    /// finishes first.
    init(
        characteristic: StrapCharacteristic,
        value: Data?,
        isConnecting: Bool
    ) {
        guard !isConnecting,
            let value
        else {
            self = .ignore
            return
        }

        switch characteristic {
        case .heartRateMeasurement:
            self = .heartRate(value)

        case .batteryLevel:
            self = StrapConnection.batteryPercent(from: value).map { .batteryLevel($0) } ?? .ignore

        case .other:
            self = .ignore
        }
    }
}
