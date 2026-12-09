// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter

/// Scans for heart-rate straps with CoreBluetooth while Dart listens to
/// `scanForHeartRateStraps` (see pigeons/ble_api.dart), and stops when Dart
/// cancels.
///
/// Flutter calls it on the main thread. It keeps the event sink there, in
/// `DartEvents`, and hands the scan itself to `CentralScan` on `BleActor`,
/// off the main thread.
///
/// Not itself actor-isolated: it subclasses Pigeon's generated handler,
/// which has no actor isolation, and a subclass can't change that.
final class BleStrapScanner: ScanForHeartRateStrapsStreamHandler {
    private let scan: CentralScan
    private let events: DartEvents<BleScanEvent>
    /// Where a call that arrives off the main thread is reported.
    private let tracker: any ErrorTracker

    init(tracker: any ErrorTracker) {
        let events = DartEvents<BleScanEvent>()
        self.tracker = tracker
        self.events = events
        self.scan = CentralScan(
            tracker: tracker,
            events: events
        )

        super.init()
    }

    override func onListen(
        withArguments arguments: Any?,
        sink: PigeonEventSink<BleScanEvent>
    ) {
        // Flutter calls stream handlers on its platform thread, which on iOS is
        // the main thread, but FlutterStreamHandler has no actor isolation, so
        // Swift can't know that. runOnMainThread runs this right away there, or,
        // if Flutter ever broke that contract, reports it and moves it there.
        //
        // Pigeon's generated PigeonEventSink isn't marked Sendable, so Swift
        // won't hand it to main-actor code. `nonisolated(unsafe)` switches off
        // that one check for this one value: safe because DartEvents calls the
        // sink only on the main thread, and nothing else uses it.
        nonisolated(unsafe) let flutterSink = sink
        let events = events
        let scan = scan
        runOnMainThread(reportingTo: tracker) {
            events.startSending(to: flutterSink)
            // After the sink is set, so the scan's first events have somewhere
            // to go.
            BleActor.dispatch {
                scan.start()
            }
        }
    }

    override func onCancel(withArguments arguments: Any?) {
        // See onListen.
        let events = events
        let scan = scan
        runOnMainThread(reportingTo: tracker) {
            events.stopSending()
            BleActor.dispatch {
                scan.stop()
            }
        }
    }
}
