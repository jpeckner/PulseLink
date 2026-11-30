// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation

/// Runs `operation` on the main thread, for code that a framework (such as
/// Flutter, calling a Pigeon handler) should already be calling there, but
/// without actor isolation Swift can see.
///
/// On the main thread it runs `operation` right away. If not (a framework
/// broke its contract), it reports that to `tracker`, naming `method`, and
/// moves `operation` to the main thread rather than losing the call. That
/// hop is `async`: a `sync` hop to the main thread from another thread
/// deadlocks if the main thread is waiting on that thread. The main queue
/// runs blocks in order, so calls hopped this way keep their order.
/// `operation` is `@Sendable`, so it can only carry values that are safe to
/// move between threads.
func runOnMainThread(
    reportingTo tracker: any ErrorTracker,
    method: String = #function,
    operation: @escaping @Sendable @MainActor () -> Void
) {
    if Thread.isMainThread {
        // On the main thread, so this can't fail.
        MainActor.assumeIsolated {
            operation()
        }

        return
    }

    tracker.logError(
        message: "\(method) was called off the main thread, so it was moved there",
        category: "MainThread",
        error: nil
    )
    DispatchQueue.main.async {
        // The main queue runs on the main thread, so this can't fail.
        MainActor.assumeIsolated {
            operation()
        }
    }
}
