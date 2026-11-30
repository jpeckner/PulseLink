// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation

/// The actor all of the app's Bluetooth work runs on, off the main thread.
///
/// Its executor is one serial dispatch queue, `queue`, which is also the
/// queue every `CBCentralManager` is created with, so CoreBluetooth calls
/// the delegate methods there too. Code marked `@BleActor` can only run on
/// that queue, which the compiler checks, the same way `@MainActor` code
/// can only run on the main thread. That's what stops Flutter's calls and
/// CoreBluetooth's callbacks from racing on the same state.
///
/// Work reaches the actor three ways:
///
/// - From the main thread (Flutter's calls), with `dispatch(operation:)`,
///   which queues it in order.
/// - From an `await`, which Swift sends to the actor itself.
/// - From a CoreBluetooth delegate method, already on `queue` but without
///   actor isolation Swift can see, with `runOnQueue(reportingTo:operation:)`.
///   If CoreBluetooth ever called it from elsewhere, that reports it and
///   moves the work to `queue` instead of losing it.
///
/// Only the last step of sending to Dart happens on the main thread, in
/// `DartEvents`.
@globalActor
actor BleActor {
    static let shared = BleActor()

    /// The serial queue this actor runs on, and CoreBluetooth calls back on.
    static let queue: DispatchSerialQueue = {
        let queue = DispatchSerialQueue(label: "PulseLink.BLE")
        queue.setSpecific(key: onQueueKey, value: true)
        return queue
    }()

    /// Set on `queue`, so `isOnQueue` can tell when code is running on it.
    private static let onQueueKey = DispatchSpecificKey<Bool>()

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        Self.queue.asUnownedSerialExecutor()
    }

    /// Whether the caller is on `queue`, without stopping the app if it
    /// isn't.
    nonisolated static var isOnQueue: Bool {
        DispatchQueue.getSpecific(key: onQueueKey) == true
    }

    /// Runs `operation` on this actor from the main thread or anywhere else,
    /// after the work already queued.
    nonisolated static func dispatch(operation: @escaping @Sendable @BleActor () -> Void) {
        queue.async {
            runAlreadyOnQueue(operation: operation)
        }
    }

    /// Runs `operation` on this actor now, for code that should already be
    /// on `queue`, such as a CoreBluetooth delegate method.
    ///
    /// If it isn't (a framework broke its contract), this reports that to
    /// `tracker`, naming `method`, and moves `operation` to `queue` with
    /// `sync`, rather than losing the event. `sync` finishes before the
    /// caller returns, so the event keeps its place among the others: an
    /// `async` hop could let a later disconnect overtake it. It can't
    /// deadlock, since nothing on `queue` waits on another queue, and the
    /// caller isn't on `queue`. `operation` is `@Sendable`, so it can only
    /// carry values that are safe to move between threads.
    nonisolated static func runOnQueue(
        reportingTo tracker: any ErrorTracker,
        method: String = #function,
        operation: @Sendable @BleActor () -> Void
    ) {
        if isOnQueue {
            runAlreadyOnQueue(operation: operation)
            return
        }

        tracker.logError(
            message: "\(method) was called off the Bluetooth queue, so it was moved there",
            category: "BleQueue",
            error: nil
        )
        queue.sync {
            runAlreadyOnQueue(operation: operation)
        }
    }

    /// Runs `operation` with this actor's isolation. Only for code already
    /// running on `queue`, the actor's executor: a block `dispatch` or
    /// `runOnQueue` queued there, or one `runOnQueue` has checked is there.
    ///
    /// Swift has no `assumeIsolated` for a custom global actor, and won't
    /// call `@BleActor` code synchronously from a dispatch block on any iOS
    /// version, even inside the actor-level `shared.assumeIsolated`. So this
    /// does what Swift's own `MainActor.assumeIsolated` does after its check:
    /// it calls the closure as if it had no isolation. The cast changes only
    /// the type the compiler sees, not the closure, and it's safe because
    /// both callers are on `queue`. It's the callers' check that matters: the
    /// runtime's own (`shared.assumeIsolated`, which also needs iOS 18 for a
    /// dispatch queue) could only agree with it or stop the app.
    private nonisolated static func runAlreadyOnQueue(operation: @BleActor () -> Void) {
        withoutActuallyEscaping(operation) { isolated in
            unsafeBitCast(isolated, to: (() -> Void).self)()
        }
    }
}
