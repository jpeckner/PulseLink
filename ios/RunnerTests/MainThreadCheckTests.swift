// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import Runner

/// Records what ran on the main thread.
@MainActor
private final class MainRecorder {
    var ran = false
    var ranOnMainThread = false

    nonisolated init() {}

    func record() {
        ran = true
        ranOnMainThread = Thread.isMainThread
    }
}

struct MainThreadCheckTests {
    @Test @MainActor
    func runsRightAwayOnTheMainThreadWithoutReporting() {
        let tracker = RecordingErrorTracker()
        let recorder = MainRecorder()

        runOnMainThread(reportingTo: tracker, method: "probe()") {
            recorder.record()
        }

        #expect(recorder.ran)
        #expect(tracker.errors.isEmpty)
    }

    @Test
    func movesACallOffTheMainThreadThereAndReportsIt() async {
        let tracker = RecordingErrorTracker()
        let recorder = MainRecorder()

        await Task.detached {
            runOnMainThread(reportingTo: tracker, method: "probe()") {
                recorder.record()
            }
        }.value

        // Queued on the main queue after the hop.
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                continuation.resume()
            }
        }

        #expect(await recorder.ran)
        #expect(await recorder.ranOnMainThread)
        #expect(
            tracker.errors == [
                RecordingErrorTracker.Entry(
                    message: "probe() was called off the main thread, so it was moved there",
                    category: "MainThread",
                    errorDescription: nil
                ),
            ]
        )
    }
}
