// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import PulseLinkWatch

private func snapshot(
    sentAt seconds: TimeInterval,
    status: HeartRateStatus = .waiting
) -> HeartRateSnapshot {
    HeartRateSnapshot(
        sentAt: Date(timeIntervalSince1970: seconds),
        status: status,
        latestReading: nil,
        saveStatus: .saving
    )
}

/// These don't activate a session: `receive` and `reachabilityDidChange`
/// are what the WatchConnectivity callbacks call.
@MainActor
struct PhoneConnectionTests {
    /// Unreachable from launch until activation says otherwise, so the
    /// banner shows only if activation takes longer than the grace period.
    @Test func startsWithNothingFromThePhone() {
        let before = Date()
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        #expect(connection.snapshot == nil)
        let since = connection.phoneUnreachableSince
        #expect(since.map { $0 >= before && $0 <= Date() } == true)
    }

    @Test func showsTheFirstSnapshot() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(snapshot: snapshot(sentAt: 10))
        #expect(connection.snapshot == snapshot(sentAt: 10))
    }

    @Test func showsANewerSnapshot() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(snapshot: snapshot(sentAt: 10))
        connection.receive(snapshot: snapshot(sentAt: 11, status: .receiving))
        #expect(connection.snapshot == snapshot(sentAt: 11, status: .receiving))
    }

    /// A live message and the application context can arrive in either
    /// order; the older one mustn't replace the newer.
    @Test func ignoresAnOlderSnapshot() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(snapshot: snapshot(sentAt: 11, status: .receiving))
        connection.receive(snapshot: snapshot(sentAt: 10))
        #expect(connection.snapshot == snapshot(sentAt: 11, status: .receiving))
    }

    /// The same snapshot arrives twice, as a message and as the context.
    @Test func ignoresASnapshotSentAtTheSameTime() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(snapshot: snapshot(sentAt: 10, status: .receiving))
        connection.receive(snapshot: snapshot(sentAt: 10))
        #expect(connection.snapshot == snapshot(sentAt: 10, status: .receiving))
    }

    @Test func recordsWhenThePhoneBecameUnreachable() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.reachabilityDidChange(isReachable: true, at: Date(timeIntervalSince1970: 10))
        #expect(connection.phoneUnreachableSince == nil)
        connection.reachabilityDidChange(isReachable: false, at: Date(timeIntervalSince1970: 20))
        #expect(connection.phoneUnreachableSince == Date(timeIntervalSince1970: 20))
    }

    /// Another "unreachable" while already unreachable keeps the first time,
    /// so the grace period runs from when it started.
    @Test func keepsTheFirstUnreachableTime() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.reachabilityDidChange(isReachable: true, at: Date(timeIntervalSince1970: 10))
        connection.reachabilityDidChange(isReachable: false, at: Date(timeIntervalSince1970: 20))
        connection.reachabilityDidChange(isReachable: false, at: Date(timeIntervalSince1970: 25))
        #expect(connection.phoneUnreachableSince == Date(timeIntervalSince1970: 20))
    }

    @Test func clearsTheUnreachableTimeWhenReachableAgain() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.reachabilityDidChange(isReachable: true, at: Date(timeIntervalSince1970: 21))
        #expect(connection.phoneUnreachableSince == nil)
        connection.reachabilityDidChange(isReachable: false, at: Date(timeIntervalSince1970: 30))
        #expect(connection.phoneUnreachableSince == Date(timeIntervalSince1970: 30))
    }

    @Test func decodesASnapshotWithoutReporting() {
        let tracker = RecordingErrorTracker()
        let connection = PhoneConnection(tracker: tracker)
        let sent = snapshot(sentAt: 10)

        #expect(connection.decode(dictionary: sent.dictionary, from: "message")?.snapshot == sent)
        #expect(tracker.errors.isEmpty)
    }

    @Test func reportsASnapshotItCantRead() {
        let tracker = RecordingErrorTracker()
        let connection = PhoneConnection(tracker: tracker)

        #expect(connection.decode(dictionary: ["unexpected": true], from: "message") == nil)
        #expect(
            tracker.errors == [
                RecordingErrorTracker.Entry(
                    message: "Ignored a message the watch can't read",
                    category: "Phone",
                    errorDescription: nil
                ),
            ]
        )
    }

    // Debug and profile builds' demo label.

    @Test func decodesTheSourceWithItsSnapshot() {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        var message = snapshot(sentAt: 10).dictionary
        message[HeartRateSource.messageKey] = HeartRateSource.demo.rawValue

        let decoded = connection.decode(dictionary: message, from: "message")
        #expect(decoded?.snapshot == snapshot(sentAt: 10))
        #expect(decoded?.heartRateSource == .demo)
    }

    @Test func showsTheSourceWithItsSnapshot() throws {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(message: try message(sentAt: 10, source: .demo))
        #expect(connection.snapshot == snapshot(sentAt: 10))
        #expect(connection.heartRateSource == .demo)
    }

    /// An older message's label mustn't replace the newer one's.
    @Test func ignoresAnOlderMessagesSource() throws {
        let connection = PhoneConnection(tracker: RecordingErrorTracker())
        connection.receive(message: try message(sentAt: 11, source: .strap))
        connection.receive(message: try message(sentAt: 10, source: .demo))
        #expect(connection.snapshot == snapshot(sentAt: 11))
        #expect(connection.heartRateSource == .strap)
    }

    private func message(
        sentAt seconds: TimeInterval,
        source: HeartRateSource
    ) throws -> PhoneMessage {
        var dictionary = snapshot(sentAt: seconds).dictionary
        dictionary[HeartRateSource.messageKey] = source.rawValue
        return try #require(PhoneMessage(dictionary: dictionary))
    }
}
