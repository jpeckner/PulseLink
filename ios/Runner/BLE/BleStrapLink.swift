// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter

/// Connects to a strap for Dart (`BleConnectionApi`) and streams its events
/// (`strapEvents`), both declared in pigeons/ble_api.dart. Hands each call to
/// `StrapConnection`, on `BleActor`, off the main thread; keeps the event
/// sink on the main thread, in `DartEvents`.
///
/// Not itself actor-isolated: it subclasses Pigeon's generated stream
/// handler, which has no actor isolation, and a subclass can't change that.
final class BleStrapLink: StrapEventsStreamHandler {
    private let connection: StrapConnection
    private let events: DartEvents<BleStrapEvent>
    /// Where a call that arrives off the main thread is reported.
    private let tracker: any ErrorTracker

    init(tracker: any ErrorTracker) {
        let events = DartEvents<BleStrapEvent>()
        self.tracker = tracker
        self.events = events
        self.connection = StrapConnection(
            tracker: tracker,
            events: events
        )

        super.init()
    }

    override func onListen(
        withArguments arguments: Any?,
        sink: PigeonEventSink<BleStrapEvent>
    ) {
        // See BleStrapScanner.onListen: Flutter calls this on the main thread,
        // and DartEvents calls the sink only there.
        nonisolated(unsafe) let flutterSink = sink
        let events = events
        runOnMainThread(reportingTo: tracker) {
            events.startSending(to: flutterSink)
        }
    }

    override func onCancel(withArguments arguments: Any?) {
        let events = events
        runOnMainThread(reportingTo: tracker) {
            events.stopSending()
        }
    }
}

/// Dart's connect and disconnect calls.
extension BleStrapLink: BleConnectionApi {
    func connect(strapId: String) async throws -> BleConnectResult {
        // No queue check needed: awaiting a BleActor method runs it on
        // BleActor, whichever thread this started on.
        switch await connection.connect(strapId: strapId) {
        case .connected:
            return BleConnected()

        case .cancelled:
            return BleConnectCancelled()

        case .failed(let reason):
            return BleConnectFailed(reason: reason)
        }
    }

    func disconnect() throws {
        // Runs after any call Dart made before it, since BleActor.dispatch
        // queues in order.
        let connection = connection
        BleActor.dispatch {
            connection.disconnect()
        }
    }
}
