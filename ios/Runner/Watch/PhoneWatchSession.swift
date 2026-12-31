// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import WatchConnectivity

/// The iPhone's side of WatchConnectivity: sends heart-rate snapshots to the
/// watch app, as live messages and as the application context.
///
/// `@MainActor` because Dart's calls (through `WatchLink`) and
/// WatchConnectivity's callbacks share its state. Unlike CoreBluetooth,
/// WatchConnectivity calls its delegate on a background queue, so each
/// delegate method below copies what it needs into `Sendable` values and
/// then hops to the main actor.
@MainActor
final class PhoneWatchSession: NSObject {
    /// The newest snapshot Dart asked to make the application context,
    /// whatever happened to it. It's sent again when the watch's state
    /// changes: once activation finishes, when the watch app is installed, and
    /// (live) when it opens. Dart only sends a snapshot when the heart rate
    /// changes, so without this a watch app installed or opened while the
    /// phone's state stays the same, such as Bluetooth off, would get nothing.
    private var latestSnapshot: HeartRateSnapshot?

    private var hasRequestedActivation = false

    #if DEMO_DATA
    /// Labels each message to the watch with where the heart rate comes
    /// from. Debug and profile builds only.
    private var demoLabel = DemoMessageLabel()
    #endif

    /// Where failures to reach the watch, and normal events, are reported.
    /// Called from WatchConnectivity's background queue too, so it's
    /// `Sendable`.
    private let tracker: any ErrorTracker

    /// `nonisolated` so `WatchLink`, which has no actor isolation, can create
    /// one. It only sets up the properties above, which needs no particular
    /// thread.
    nonisolated init(tracker: any ErrorTracker) {
        self.tracker = tracker
        super.init()
    }

    /// The default session, or nil on a device that can't talk to a watch.
    /// Looked up on the main actor rather than stored by `init`, because
    /// `WCSession` isn't `Sendable`.
    private var session: WCSession? {
        WCSession.isSupported() ? WCSession.default : nil
    }

    /// Starts activating the session, once. Apple recommends doing it early,
    /// so `WatchLink` calls it at launch; sending also calls it, in case.
    func activate() {
        guard let session,
            !hasRequestedActivation
        else {
            return
        }

        hasRequestedActivation = true
        session.delegate = self
        session.activate()
    }

    /// Sends `snapshot` as a live message if the watch app is reachable, and
    /// otherwise drops it.
    func sendLive(snapshot: HeartRateSnapshot) -> WatchDeliveryOutcome {
        activate()
        switch LiveSnapshotAction(state: state) {
        case .send:
            guard let session else {
                return .unsupported
            }

            // No reply handler: the phone doesn't wait for the watch. The error
            // handler runs on a background queue, so it only reports.
            let tracker = tracker
            session.sendMessage(message(snapshot: snapshot), replyHandler: nil) { @Sendable error in
                tracker.logError(message: "A live snapshot didn't reach the watch", category: "Watch", error: error)
            }

            return .sent

        case .drop(let outcome):
            return outcome
        }
    }

    /// Makes `snapshot` the application context, or holds it until the
    /// session is activated. Either way it's kept as `latestSnapshot`.
    func updateApplicationContext(snapshot: HeartRateSnapshot) -> WatchDeliveryOutcome {
        activate()
        latestSnapshot = snapshot
        switch ApplicationContextAction(state: state) {
        case .update:
            return setApplicationContext(snapshot: snapshot)

        case .hold:
            return .pending

        case .drop(let outcome):
            return outcome
        }
    }

    private var state: WatchSessionState {
        guard let session else {
            return .unsupported
        }

        return WatchSessionState(
            activation: session.activationState,
            isPaired: session.isPaired,
            isWatchAppInstalled: session.isWatchAppInstalled,
            isReachable: session.isReachable
        )
    }

    private func setApplicationContext(snapshot: HeartRateSnapshot) -> WatchDeliveryOutcome {
        guard let session else {
            return .unsupported
        }

        do {
            try session.updateApplicationContext(message(snapshot: snapshot))
            return .sent
        } catch {
            tracker.logError(message: "Couldn't update the application context", category: "Watch", error: error)
            return .failed
        }
    }

    /// What the watch is sent for `snapshot`: its dictionary, and in debug and
    /// profile builds, where the heart rate comes from.
    private func message(snapshot: HeartRateSnapshot) -> [String: Any] {
        #if DEMO_DATA
        return demoLabel.message(snapshot: snapshot)
        #else
        return snapshot.dictionary
        #endif
    }

    /// Sets the latest snapshot as the application context once the session
    /// can take it.
    private func activationDidComplete(errorDescription: String?) {
        if let errorDescription {
            tracker.logError(
                message: "WatchConnectivity didn't activate: \(errorDescription)",
                category: "Watch",
                error: nil
            )
        }

        resendLatestContext()
    }

    /// Sets the latest snapshot as the application context again, if the
    /// session can take it now.
    private func resendLatestContext() {
        guard let latestSnapshot else {
            return
        }

        switch ApplicationContextAction(state: state) {
        case .update:
            // Nobody is waiting for this outcome; a failure is reported.
            _ = setApplicationContext(snapshot: latestSnapshot)

        case .hold:
            // Still not activated, such as after an error; set on the next
            // activation.
            break

        case .drop(let outcome):
            tracker.logInfo(
                message: "Didn't resend the application context: \(String(describing: outcome))",
                category: "Watch"
            )
        }
    }

    /// The watch app may have just opened: sends it the latest snapshot live,
    /// so it doesn't wait for the heart rate to change.
    private func reachabilityDidChange() {
        guard let latestSnapshot else {
            return
        }

        switch LiveSnapshotAction(state: state) {
        case .send:
            // Nobody is waiting for this outcome; a failure is reported.
            _ = sendLive(snapshot: latestSnapshot)

        case .drop:
            // The watch app closed or went out of range: nothing to send to.
            break
        }
    }

    /// The user switched to another Apple Watch. iOS requires activating
    /// again, which then sets the latest snapshot on the new watch.
    private func didDeactivate() {
        session?.activate()
    }
}

// WCSessionDelegate sets these methods' parameter labels, including `_`.
// swiftlint:disable no_unnamed_parameters
/// WatchConnectivity calls these on a background queue, so each is
/// `nonisolated`, copies what it needs into `Sendable` values, and hops to
/// the main actor before touching any state.
extension PhoneWatchSession: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let errorDescription = error.map { String(describing: $0) }

        Task { @MainActor in
            self.activationDidComplete(errorDescription: errorDescription)
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        // Nothing to do: the session deactivates next. Context updates until
        // then are held.
        tracker.logInfo(message: "WatchConnectivity became inactive", category: "Watch")
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        Task { @MainActor in
            self.didDeactivate()
        }
    }

    /// A watch was paired or unpaired, or the watch app was installed or
    /// removed.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.resendLatestContext()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.reachabilityDidChange()
        }
    }
}

// swiftlint:enable no_unnamed_parameters

// Debug and profile builds only. See `HeartRateSource`.
#if DEMO_DATA
extension PhoneWatchSession {
    /// Labels what the watch shows with `heartRateSource` from now on, and
    /// sends the latest snapshot again, relabelled. Dart may send nothing
    /// new: switching sources can leave the phone's state looking the same,
    /// such as waiting.
    func show(heartRateSource: HeartRateSource) {
        guard heartRateSource != demoLabel.heartRateSource else {
            return
        }

        demoLabel.switchTo(heartRateSource: heartRateSource, latestReading: latestSnapshot?.latestReading)
        guard let latestSnapshot else {
            return
        }

        // Stamped now, so the watch takes it over the one it's showing.
        let relabelled = HeartRateSnapshot(
            sentAt: Date(),
            status: latestSnapshot.status,
            latestReading: latestSnapshot.latestReading,
            saveStatus: latestSnapshot.saveStatus
        )
        // Nobody is waiting for these outcomes; a failure is reported.
        _ = updateApplicationContext(snapshot: relabelled)
        _ = sendLive(snapshot: relabelled)
    }
}

/// Labels the phone's messages to the watch with where the heart rate comes
/// from, and keeps a reading from the other source out of them. Debug and
/// profile builds only.
struct DemoMessageLabel {
    /// Where the heart rate comes from now.
    private(set) var heartRateSource: HeartRateSource = .strap

    /// The latest reading when the source last changed. It came from the
    /// other source, so it's left out of what the watch is sent, though Dart
    /// keeps sending it until a new reading arrives.
    private var readingFromOtherSource: HeartRateReading?

    /// Switches to `heartRateSource`, from when `latestReading`, from the
    /// source before, was the latest.
    mutating func switchTo(
        heartRateSource: HeartRateSource,
        latestReading: HeartRateReading?
    ) {
        self.heartRateSource = heartRateSource
        readingFromOtherSource = latestReading
    }

    /// `snapshot`'s dictionary, labelled, and without its reading if that
    /// came from the other source.
    func message(snapshot: HeartRateSnapshot) -> [String: Any] {
        var shown = snapshot
        if let reading = snapshot.latestReading,
            reading == readingFromOtherSource
        {
            shown = HeartRateSnapshot(
                sentAt: snapshot.sentAt,
                status: snapshot.status,
                latestReading: nil,
                saveStatus: snapshot.saveStatus
            )
        }

        var message = shown.dictionary
        message[HeartRateSource.messageKey] = heartRateSource.rawValue
        return message
    }
}
#endif
