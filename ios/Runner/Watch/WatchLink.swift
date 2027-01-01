// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

/// Dart's calls to send heart-rate snapshots to the watch
/// (`WatchSessionApi`, declared in pigeons/watch_api.dart). Turns each into
/// the shared `HeartRateSnapshot`, then hands it to `PhoneWatchSession`.
///
/// Not `@MainActor`, like `BleStrapLink`: Pigeon's protocol has no actor
/// isolation. Each call converts its snapshot before hopping to the main
/// actor, so only `Sendable` values cross.
final class WatchLink {
    private let session: PhoneWatchSession
    /// Where a malformed snapshot from Dart is reported.
    private let tracker: any ErrorTracker

    /// Starts activating WatchConnectivity straight away, as Apple recommends,
    /// rather than on Dart's first call.
    init(tracker: any ErrorTracker) {
        self.tracker = tracker
        let session = PhoneWatchSession(tracker: tracker)
        self.session = session
        Task { @MainActor in
            session.activate()
        }
    }
}

extension WatchLink: WatchSessionApi {
    func sendLiveSnapshot(snapshot: WatchHeartRateSnapshot) async throws -> WatchDeliveryOutcome {
        guard let snapshot = HeartRateSnapshot(pigeon: snapshot) else {
            tracker.logError(message: "Dropped a malformed live snapshot from Dart", category: "Watch", error: nil)
            return .failed
        }

        // No thread check needed: awaiting a main-actor method runs it on the
        // main actor, whichever thread this started on.
        return await session.sendLive(snapshot: snapshot)
    }

    func updateApplicationContext(
        snapshot: WatchHeartRateSnapshot
    ) async throws -> WatchDeliveryOutcome {
        guard let snapshot = HeartRateSnapshot(pigeon: snapshot) else {
            tracker.logError(
                message: "Dropped a malformed application context from Dart",
                category: "Watch",
                error: nil
            )
            return .failed
        }

        return await session.updateApplicationContext(snapshot: snapshot)
    }
}

// Debug and profile builds only, like DemoWatchApi.pigeon.swift.
#if DEMO_DATA
/// Dart's call to label the watch's heart rate as demo data or a strap's
/// (`DemoWatchApi`, declared in pigeons/demo_watch_api.dart).
extension WatchLink: DemoWatchApi {
    func showHeartRateSource(source: DemoWatchHeartRateSource) throws {
        let heartRateSource = HeartRateSource(pigeon: source)
        let session = session
        // Pigeon calls this on the main thread, so it runs straight away,
        // before any later snapshot from Dart.
        runOnMainThread(reportingTo: tracker) {
            session.show(heartRateSource: heartRateSource)
        }
    }
}
#endif
