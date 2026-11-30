// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter
import Foundation
import Testing

@testable import Runner

/// Records values on `BleActor`, to check what ran there and in which order.
@BleActor
private final class ActorRecorder {
    var values: [Int] = []

    nonisolated init() {}
}

/// Set on BleActor.queue and read once `queue.sync` has returned, which
/// orders the write before the read, so it needs no lock.
private final class RanFlag: @unchecked Sendable {
    var ran = false
}

struct BleActorTests {
    @Test
    func runOnQueueRunsOnTheQueueWithoutReporting() async {
        let tracker = RecordingErrorTracker()
        let recorder = ActorRecorder()

        // As a CoreBluetooth delegate method does: on the queue, with no
        // isolation Swift can see.
        BleActor.queue.sync {
            BleActor.runOnQueue(reportingTo: tracker, method: "probe()") {
                recorder.values.append(1)
            }
        }

        let values = await recorder.values
        #expect(values == [1])
        #expect(tracker.errors.isEmpty)
    }

    @Test
    func runOnQueueMovesACallOffTheQueueThereAndReportsIt() {
        let tracker = RecordingErrorTracker()
        let flag = RanFlag()

        // This test doesn't run on BleActor.queue.
        BleActor.runOnQueue(reportingTo: tracker, method: "probe()") {
            flag.ran = BleActor.isOnQueue
        }

        // Ran on the queue before runOnQueue returned: the hop is synchronous,
        // so the event keeps its place.
        #expect(flag.ran)
        #expect(
            tracker.errors == [
                RecordingErrorTracker.Entry(
                    message: "probe() was called off the Bluetooth queue, so it was moved there",
                    category: "BleQueue",
                    errorDescription: nil
                ),
            ]
        )
    }

    @Test
    func dispatchRunsWorkOnTheActorInOrder() async {
        let recorder = ActorRecorder()

        for value in 1...5 {
            BleActor.dispatch {
                recorder.values.append(value)
            }
        }

        // Queued after the five blocks, on the same serial queue.
        let values = await recorder.values
        #expect(values == [1, 2, 3, 4, 5])
    }

    @Test
    func runAlreadyOnQueueRunsWithTheActorsIsolation() async {
        let recorder = ActorRecorder()

        // As a CoreBluetooth delegate method does: on the queue, with no
        // isolation Swift can see.
        BleActor.queue.sync {
            BleActor.runAlreadyOnQueue {
                recorder.values.append(7)
            }
        }

        let values = await recorder.values
        #expect(values == [7])
    }

    /// iOS 17's path, which skips the runtime's isolation check. The
    /// simulator runs a newer iOS, so this calls it directly.
    @Test
    func runSkippingIsolationCheckRunsWithTheActorsIsolation() async {
        let recorder = ActorRecorder()

        BleActor.queue.sync {
            BleActor.runSkippingIsolationCheck {
                recorder.values.append(17)
            }
        }

        let values = await recorder.values
        #expect(values == [17])
    }
}

/// Collects what a Pigeon event sink receives, and on which thread.
@MainActor
private final class SinkRecorder {
    var values: [Int] = []
    var allOnMainThread = true

    var sink: PigeonEventSink<Int> {
        PigeonEventSink { value in
            self.allOnMainThread = self.allOnMainThread && Thread.isMainThread
            if let value = value as? Int {
                self.values.append(value)
            }
        }
    }
}

@MainActor
struct DartEventsTests {
    @Test
    func sendsEventsFromTheBleQueueToTheMainThreadInOrder() async {
        let recorder = SinkRecorder()
        let events = DartEvents<Int>()
        events.startSending(to: recorder.sink)

        BleActor.queue.sync {
            for value in 1...3 {
                events.send {
                    value
                }
            }
        }

        await mainQueueDrained()
        #expect(recorder.values == [1, 2, 3])
        #expect(recorder.allOnMainThread)
    }

    @Test
    func dropsEventsStillOnTheirWayWhenDartStopsListening() async {
        let recorder = SinkRecorder()
        let events = DartEvents<Int>()
        events.startSending(to: recorder.sink)

        BleActor.queue.sync {
            events.send {
                1
            }
        }

        events.stopSending()
        await mainQueueDrained()
        #expect(recorder.values.isEmpty)
    }

    /// Waits until the main queue has run everything queued on it so far.
    private func mainQueueDrained() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume()
            }
        }
    }
}
