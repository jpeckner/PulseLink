// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Observation
import WatchConnectivity

/// The watch's side of WatchConnectivity: receives the iPhone app's
/// heart-rate snapshots, and tracks whether the iPhone is reachable.
///
/// Snapshots arrive two ways: as live messages while the watch app is open,
/// and as the application context, which is also there at launch. The two
/// can arrive in any order, so the newest by `sentAt` wins.
///
/// `@MainActor` because SwiftUI reads its state. WatchConnectivity calls its
/// delegate on a background queue, so each delegate method below decodes
/// what it needs into `Sendable` values, then hops to the main actor.
@MainActor
@Observable
final class PhoneConnection: NSObject {
    /// The newest snapshot received, or nil before the first.
    private(set) var snapshot: HeartRateSnapshot?

    #if DEMO_DATA
    /// Where the heart rate in `snapshot` comes from, sent with it, or nil
    /// if the phone didn't say. Debug and profile builds only.
    private(set) var heartRateSource: HeartRateSource?
    #endif

    /// When the iPhone stopped being reachable, or nil while it's reachable.
    /// Not a plain flag: WatchConnectivity reports the iPhone unreachable for
    /// a moment whenever the app wakes, such as on raising the wrist, so
    /// `WatchHeartRateDisplay` only shows it once it has lasted a while.
    ///
    /// Unreachable from launch until activation says otherwise. The phone
    /// app being closed doesn't make the iPhone unreachable; snapshots just
    /// stop arriving, and the last reading goes stale.
    private(set) var phoneUnreachableSince: Date? = Date()

    @ObservationIgnored private var hasRequestedActivation = false

    /// Where snapshots the watch can't read, and a failed activation, are
    /// reported. Called from WatchConnectivity's background queue too, so
    /// it's `Sendable`.
    @ObservationIgnored private let tracker: any ErrorTracker

    /// `nonisolated` so the app can create one as a property's initial
    /// value. It only sets up the properties above, which needs no particular
    /// thread.
    nonisolated init(tracker: any ErrorTracker) {
        self.tracker = tracker
        super.init()
    }

    /// Starts activating the session, once. When it's activated, the latest
    /// application context and the iPhone's reachability are read.
    func activate() {
        guard WCSession.isSupported(),
            !hasRequestedActivation
        else {
            return
        }

        hasRequestedActivation = true
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    /// Shows `snapshot`, unless the one already shown was sent at the same
    /// time or later.
    func receive(snapshot: HeartRateSnapshot) {
        guard isNewer(snapshot: snapshot) else {
            return
        }

        self.snapshot = snapshot
    }

    /// Shows what a message or application context held.
    func receive(message: PhoneMessage) {
        #if DEMO_DATA
        // The source goes with its snapshot, or not at all.
        guard isNewer(snapshot: message.snapshot) else {
            return
        }

        snapshot = message.snapshot
        heartRateSource = message.heartRateSource
        #else
        receive(snapshot: message.snapshot)
        #endif
    }

    private func isNewer(snapshot: HeartRateSnapshot) -> Bool {
        guard let current = self.snapshot else {
            return true
        }

        return snapshot.sentAt > current.sentAt
    }

    /// Records whether the iPhone is reachable, as of `date`. While it stays
    /// unreachable, the time it first became so is kept.
    func reachabilityDidChange(
        isReachable: Bool,
        at date: Date
    ) {
        if isReachable {
            phoneUnreachableSince = nil
        } else if phoneUnreachableSince == nil {
            phoneUnreachableSince = date
        }
    }

    /// Decodes a message or application context, or reports why it
    /// couldn't, such as one from a newer phone app. Then the last good
    /// snapshot stays on screen.
    nonisolated func decode(
        dictionary: [String: Any],
        from channel: StaticString
    ) -> PhoneMessage? {
        guard let message = PhoneMessage(dictionary: dictionary) else {
            tracker.logError(message: "Ignored a \(channel) the watch can't read", category: "Phone", error: nil)
            return nil
        }

        return message
    }
}

// WCSessionDelegate sets these methods' parameter labels, including `_`.
// swiftlint:disable no_unnamed_parameters
/// WatchConnectivity calls these on a background queue, so each is
/// `nonisolated`, turns what it needs into `Sendable` values, and hops to
/// the main actor before touching any state.
extension PhoneConnection: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error {
            tracker.logError(message: "WatchConnectivity didn't activate", category: "Phone", error: error)
        }

        // Empty until the phone has set a context, such as on first launch.
        let context = session.receivedApplicationContext
        let message = context.isEmpty ? nil : decode(dictionary: context, from: "application context")
        let isReachable = session.isReachable
        let changedAt = Date()
        Task { @MainActor in
            if let message {
                self.receive(message: message)
            }

            self.reachabilityDidChange(isReachable: isReachable, at: changedAt)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        guard let message = decode(dictionary: applicationContext, from: "application context") else {
            return
        }

        Task { @MainActor in
            self.receive(message: message)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any]
    ) {
        guard let decoded = decode(dictionary: message, from: "message") else {
            return
        }

        Task { @MainActor in
            self.receive(message: decoded)
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let isReachable = session.isReachable
        let changedAt = Date()
        Task { @MainActor in
            self.reachabilityDidChange(isReachable: isReachable, at: changedAt)
        }
    }
}

// swiftlint:enable no_unnamed_parameters

/// What one message or application context from the phone holds: a
/// snapshot, and in debug and profile builds, where its heart rate comes
/// from.
struct PhoneMessage: Equatable, Sendable {
    let snapshot: HeartRateSnapshot

    #if DEMO_DATA
    /// Nil if the phone didn't say.
    let heartRateSource: HeartRateSource?
    #endif

    /// Decodes a WatchConnectivity dictionary, or returns nil if it doesn't
    /// hold a well-formed snapshot.
    init?(dictionary: [String: Any]) {
        guard let snapshot = HeartRateSnapshot(dictionary: dictionary) else {
            return nil
        }

        self.snapshot = snapshot
        #if DEMO_DATA
        heartRateSource = HeartRateSource(message: dictionary)
        #endif
    }
}
