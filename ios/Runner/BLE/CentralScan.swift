// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import CoreBluetooth

/// Owns the scan's `CBCentralManager` and turns its callbacks into scan
/// events. A separate class because a CoreBluetooth delegate must be an
/// `NSObject`, and the Pigeon stream handler can't be.
///
/// Runs on `BleActor`, off the main thread: `start` and `stop` arrive from
/// Flutter through `BleActor.dispatch`, and CoreBluetooth calls the delegate
/// methods on `BleActor.queue` because the manager is created with it. See
/// `BleActor` for how that keeps the two from racing. Events reach Dart
/// through `DartEvents`, which hops to the main thread only to send them.
@BleActor
final class CentralScan: NSObject {
    private let heartRateService = CBUUID(string: "180D")

    /// Where a delegate call that arrives off `BleActor.queue` is reported.
    private let tracker: any ErrorTracker

    /// Where scan events go, on the main thread.
    private let events: DartEvents<BleScanEvent>

    /// Created on the first scan rather than at launch, because creating it
    /// shows the Bluetooth permission prompt.
    private var central: CBCentralManager?

    /// Whether Dart is listening, so the scan should run.
    private var isListening = false

    /// `nonisolated` so `BleStrapScanner`, which has no actor isolation, can
    /// create one. It only sets up the properties above, which needs no
    /// particular thread.
    nonisolated init(
        tracker: any ErrorTracker,
        events: DartEvents<BleScanEvent>
    ) {
        self.tracker = tracker
        self.events = events

        super.init()
    }

    func start() {
        isListening = true
        if let central {
            apply(
                central: central,
                action: ScanAction(state: central.state)
            )
        } else {
            // CoreBluetooth calls the delegate methods on the queue it's
            // given, which BleActor's isolation relies on. Its first state
            // arrives in centralManagerDidUpdateState.
            central = CBCentralManager(
                delegate: self,
                queue: BleActor.queue
            )
        }
    }

    func stop() {
        isListening = false
        if let central,
            central.isScanning
        {
            central.stopScan()
        }
    }

    /// The name to show for a strap: the one in its advertisement, which is
    /// current, or else the one iOS cached from an earlier connection.
    nonisolated static func strapName(
        advertised: String?,
        cached: String?
    ) -> String? {
        advertised ?? cached
    }
}

// CBCentralManagerDelegate sets these methods' parameter labels,
// including `_`.
// swiftlint:disable no_unnamed_parameters
/// CoreBluetooth reports Bluetooth state changes and discovered straps here,
/// on `BleActor.queue`. Its delegate protocol has no actor isolation, so
/// Swift can't know that: a method that touches the actor's state copies
/// what it needs into `Sendable` values and runs the rest with
/// `BleActor.runOnQueue`. That runs it right away on the queue, or, if
/// CoreBluetooth ever broke its contract, reports it and moves it there,
/// rather than racing, crashing or losing the event.
extension CentralScan: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        // Also called when Bluetooth is turned off or on mid-scan. Turning it
        // off stops the scan, so turning it back on starts it again here.
        // `central` isn't Sendable, so only the action it calls for moves to
        // the actor, which has its own reference to the same manager.
        let action = ScanAction(state: central.state)
        BleActor.runOnQueue(reportingTo: tracker) {
            stateChanged(action: action)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        // Touches no actor state, so it needs no queue check: DartEvents
        // takes it from any thread, and drops it if Dart isn't listening.
        let id = peripheral.identifier.uuidString
        let name = Self.strapName(
            advertised: advertisementData[CBAdvertisementDataLocalNameKey] as? String,
            cached: peripheral.name
        )
        events.send {
            BleStrapFound(
                id: id,
                name: name,
                isConnected: false
            )
        }
    }
}

// swiftlint:enable no_unnamed_parameters

private extension CentralScan {
    /// Acts on a Bluetooth state change from CoreBluetooth.
    func stateChanged(action: ScanAction) {
        guard let central else {
            // Not created yet, so this state isn't from it.
            return
        }

        apply(
            central: central,
            action: action
        )
    }

    /// Acts on a Bluetooth state: starts scanning, or tells Dart why it can't.
    func apply(
        central: CBCentralManager,
        action: ScanAction
    ) {
        guard isListening else {
            // Dart isn't listening.
            return
        }

        switch action {
        case .scan:
            central.scanForPeripherals(withServices: [heartRateService])
            events.send {
                BleScanStarted()
            }

            // A strap that's already connected to this phone (to PulseLink, or
            // to another app such as a fitness app) usually stops advertising,
            // so the scan never finds it. iOS lists those separately. They have
            // no advertisement, so the name is the one iOS cached.
            for strap in central.retrieveConnectedPeripherals(withServices: [heartRateService]) {
                let id = strap.identifier.uuidString
                let name = Self.strapName(
                    advertised: nil,
                    cached: strap.name
                )
                events.send {
                    BleStrapFound(
                        id: id,
                        name: name,
                        isConnected: true
                    )
                }
            }

        case .fail(let reason):
            events.send {
                BleScanFailed(reason: reason)
            }

        case .wait:
            break
        }
    }
}
