// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import CoreBluetooth

/// Owns the `CBCentralManager` and turns its callbacks into scan events. A
/// separate class because a CoreBluetooth delegate must be an `NSObject`,
/// and the Pigeon stream handler can't be.
///
/// Why `@MainActor`: everything here has to happen on the main thread.
///
/// - Flutter only accepts messages to Dart (`sink.success`) from its
///   platform thread, which on iOS is the main thread.
/// - `central` and `sink` are read and written by two callers: Flutter
///   (starting and stopping the scan) and CoreBluetooth (state changes and
///   discoveries). Doing all of it on one thread is what stops those calls
///   from racing, such as a discovery being sent to a sink that `stop()` is
///   clearing at the same moment.
///
/// Both frameworks already call us on the main thread: Flutter by design,
/// and CoreBluetooth because `start` passes it `queue: nil`. `@MainActor`
/// turns that convention into something the compiler checks: code that
/// could touch this class from another thread doesn't compile.
///
/// Neither framework says so in a way Swift can see, so each of the four
/// entry points (`BleStrapScanner.onListen` and `onCancel`, and the two
/// delegate methods below) first checks `Thread.isMainThread`, then uses
/// `MainActor.assumeIsolated` to tell the compiler. On the main thread
/// `assumeIsolated` can't fail, so it never stops the app. If a framework
/// ever broke its contract, the entry point reports it to the error
/// tracker and skips the call: the scan might miss an event, but there's
/// no crash and no data race, and the report says what happened.
@MainActor
final class CentralScan: NSObject {
    private let heartRateService = CBUUID(string: "180D")

    /// Where a call that arrives off the main thread is reported.
    private let tracker: any ErrorTracker

    /// Created on the first scan rather than at launch, because creating it
    /// shows the Bluetooth permission prompt.
    private var central: CBCentralManager?

    /// Where events go while Dart is listening; nil otherwise.
    private var sink: PigeonEventSink<BleScanEvent>?

    /// `nonisolated` so `BleStrapScanner`, which has no actor isolation, can
    /// create one. It only sets up the properties above, which needs no
    /// particular thread.
    nonisolated init(tracker: any ErrorTracker) {
        self.tracker = tracker

        super.init()
    }

    func start(sendingTo sink: PigeonEventSink<BleScanEvent>) {
        self.sink = sink
        if let central {
            apply(
                central: central,
                action: ScanAction(state: central.state)
            )
        } else {
            // `queue: nil` makes CoreBluetooth call the delegate methods on the
            // main queue, which the main-actor isolation above relies on. Its
            // first state arrives in centralManagerDidUpdateState.
            central = CBCentralManager(
                delegate: self,
                queue: nil
            )
        }
    }

    func stop() {
        sink = nil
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
/// CoreBluetooth reports Bluetooth state changes and discovered straps here.
/// See `CentralScan` for why each method checks the thread first.
extension CentralScan: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        // Also called when Bluetooth is turned off or on mid-scan. Turning it
        // off stops the scan, so turning it back on starts it again here.
        // CoreBluetooth calls this on the main queue because `start` passes
        // `queue: nil`, but its delegate protocol has no actor isolation, so
        // Swift can't know that. The guard checks it; see the class comment. If
        // this were ever skipped, the scan would miss one Bluetooth state change.
        guard isOnMainThread(reportingTo: tracker) else {
            return
        }

        let action = ScanAction(state: central.state)
        // CoreBluetooth calls this on the main queue (the guard above checked
        // it), and the central is only used there.
        nonisolated(unsafe) let mainThreadCentral = central
        MainActor.assumeIsolated {
            apply(
                central: mainThreadCentral,
                action: action
            )
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        // See centralManagerDidUpdateState. If this were ever skipped, the
        // picker would miss one strap until CoreBluetooth reports it again.
        guard isOnMainThread(reportingTo: tracker) else {
            return
        }

        let found = BleStrapFound(
            id: peripheral.identifier.uuidString,
            name: Self.strapName(
                advertised: advertisementData[CBAdvertisementDataLocalNameKey] as? String,
                cached: peripheral.name
            ),
            isConnected: false
        )
        MainActor.assumeIsolated {
            sink?.success(found)
        }
    }
}

// swiftlint:enable no_unnamed_parameters

private extension CentralScan {
    /// Acts on a Bluetooth state: starts scanning, or tells Dart why it can't.
    func apply(
        central: CBCentralManager,
        action: ScanAction
    ) {
        guard let sink else {
            // Dart isn't listening.
            return
        }

        switch action {
        case .scan:
            central.scanForPeripherals(withServices: [heartRateService])
            sink.success(BleScanStarted())
            // A strap that's already connected to this phone (to PulseLink, or
            // to another app such as a fitness app) usually stops advertising,
            // so the scan never finds it. iOS lists those separately. They have
            // no advertisement, so the name is the one iOS cached.
            for strap in central.retrieveConnectedPeripherals(withServices: [heartRateService]) {
                sink.success(
                    BleStrapFound(
                        id: strap.identifier.uuidString,
                        name: Self.strapName(
                            advertised: nil,
                            cached: strap.name
                        ),
                        isConnected: true
                    )
                )
            }

        case .fail(let reason):
            sink.success(BleScanFailed(reason: reason))

        case .wait:
            break
        }
    }
}
