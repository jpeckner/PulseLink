// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter

/// Scans for heart-rate straps with CoreBluetooth while Dart listens to
/// `scanForHeartRateStraps` (see pigeons/ble_api.dart), and stops when Dart
/// cancels.
///
/// Not itself `@MainActor`: it subclasses Pigeon's generated handler, which
/// has no actor isolation, and a subclass can't change that. It hands each
/// call to `CentralScan`, which is.
final class BleStrapScanner: ScanForHeartRateStrapsStreamHandler {
    private let scan: CentralScan
    /// Where a call that arrives off the main thread is reported.
    private let tracker: any ErrorTracker

    init(tracker: any ErrorTracker) {
        self.tracker = tracker
        self.scan = CentralScan(tracker: tracker)
        super.init()
    }

    override func onListen(
        withArguments arguments: Any?,
        sink: PigeonEventSink<BleScanEvent>
    ) {
        // Flutter calls stream handlers on its platform thread, which on iOS is
        // the main thread, but FlutterStreamHandler has no actor isolation, so
        // Swift can't know that. The guard checks it; assumeIsolated then tells
        // the compiler, and can't fail because the guard has just checked. If
        // Flutter ever broke that contract, the scan wouldn't start and the
        // picker would keep showing that it's looking, and the tracker would
        // report it.
        guard isOnMainThread(reportingTo: tracker) else {
            return
        }

        // Pigeon's generated PigeonEventSink isn't marked Sendable, so Swift
        // won't hand it to main-actor code, even though it's created and used
        // only on the main thread. `nonisolated(unsafe)` switches off that one
        // check for this one value: safe because everything that uses the sink
        // runs on the main thread, which the guard has just checked.
        nonisolated(unsafe) let mainThreadSink = sink
        let scan = scan
        MainActor.assumeIsolated {
            scan.start(sendingTo: mainThreadSink)
        }
    }

    override func onCancel(withArguments arguments: Any?) {
        // See onListen. If this were ever skipped, the scan would keep running
        // until the next start or stop.
        guard isOnMainThread(reportingTo: tracker) else {
            return
        }

        let scan = scan
        MainActor.assumeIsolated {
            scan.stop()
        }
    }
}
