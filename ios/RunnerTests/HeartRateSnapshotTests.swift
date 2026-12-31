// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import Runner

// Times are whole or half seconds, which survive the trip through seconds
// since 1970 exactly, so decoded snapshots compare equal.
private let sentAt = Date(timeIntervalSince1970: 1_794_000_010)
private let measuredAt = Date(timeIntervalSince1970: 1_794_000_009.5)

private func bpm(value: Int) throws -> BeatsPerMinute {
    try #require(BeatsPerMinute(value: value))
}

/// A well-formed snapshot dictionary, for tests to break one key at a time.
private func validDictionary() -> [String: Any] {
    [
        "version": 1,
        "kind": "heartRateSnapshot",
        "sentAt": 1_794_000_010.0,
        "status": "receiving",
        "latestReading": [
            "kind": "measured",
            "bpm": 72,
            "measuredAt": 1_794_000_009.5,
        ] as [String: Any],
    ]
}

struct BeatsPerMinuteTests {
    @Test(arguments: [1, 72, 250])
    func acceptsPlausibleValues(value: Int) {
        #expect(BeatsPerMinute(value: value)?.value == value)
    }

    @Test(arguments: [Int.min, -1, 0, 251, 65_535, Int.max])
    func rejectsImplausibleValues(value: Int) {
        #expect(BeatsPerMinute(value: value) == nil)
    }
}

struct HeartRateSnapshotEncodingTests {
    @Test
    func decodesTheDocumentedFormat() throws {
        let snapshot = HeartRateSnapshot(dictionary: validDictionary())

        #expect(
            snapshot
                == HeartRateSnapshot(
                    sentAt: sentAt,
                    status: .receiving,
                    latestReading: .measured(try bpm(value: 72), measuredAt: measuredAt),
                    saveStatus: .saving
                )
        )
    }

    @Test
    func encodesTheDocumentedFormat() throws {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: .failed(.connectionLost),
            latestReading: .unavailable(.noSkinContact, measuredAt: measuredAt),
            saveStatus: .saving
        )

        let dictionary = snapshot.dictionary

        #expect(dictionary["version"] as? Int == 1)
        #expect(dictionary["kind"] as? String == "heartRateSnapshot")
        #expect(dictionary["sentAt"] as? Double == 1_794_000_010)
        #expect(dictionary["source"] == nil)
        #expect(dictionary["status"] as? String == "failed")
        #expect(dictionary["failure"] as? String == "connectionLost")
        let reading = try #require(dictionary["latestReading"] as? [String: Any])
        #expect(reading["kind"] as? String == "unavailable")
        #expect(reading["reason"] as? String == "noSkinContact")
        #expect(reading["measuredAt"] as? Double == 1_794_000_009.5)
        #expect(reading["bpm"] == nil)
    }

    @Test
    func leavesOutAMissingReadingAndFailure() {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: .waiting,
            latestReading: nil,
            saveStatus: .saving
        )

        let dictionary = snapshot.dictionary

        #expect(dictionary["latestReading"] == nil)
        #expect(dictionary["failure"] == nil)
        #expect(HeartRateSnapshot(dictionary: dictionary) == snapshot)
    }

    @Test(arguments: [
        HeartRateStatus.noStrap,
        .waiting,
        .receiving,
        .failed(.bluetooth(.off)),
        .failed(.bluetooth(.unavailable)),
        .failed(.bluetooth(.permissionDenied)),
        .failed(.strapUnreachable),
        .failed(.notAHeartRateStrap),
        .failed(.connectionLost),
    ])
    func roundTripsEachStatus(status: HeartRateStatus) {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: status,
            latestReading: nil,
            saveStatus: .saving
        )

        #expect(HeartRateSnapshot(dictionary: snapshot.dictionary) == snapshot)
    }

    @Test(arguments: [
        (ReadingsSaveStatus.saving, "saving"),
        (.notSaving, "notSaving"),
    ])
    func roundTripsWhetherThePhoneIsSaving(
        saveStatus: ReadingsSaveStatus,
        code: String
    ) {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: .receiving,
            latestReading: nil,
            saveStatus: saveStatus
        )

        #expect(snapshot.dictionary["saveStatus"] as? String == code)
        #expect(HeartRateSnapshot(dictionary: snapshot.dictionary) == snapshot)
    }

    @Test
    func readsAMissingSaveStatusAsSaving() {
        // A phone from before saveStatus was added leaves it out.
        #expect(HeartRateSnapshot(dictionary: validDictionary())?.saveStatus == .saving)
    }

    @Test(arguments: [
        HeartRateUnavailableReason.noSkinContact,
        .zeroBeatsPerMinute,
        .implausibleBeatsPerMinute,
    ])
    func roundTripsEachUnavailableReason(reason: HeartRateUnavailableReason) {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: .receiving,
            latestReading: .unavailable(reason, measuredAt: measuredAt),
            saveStatus: .saving
        )

        #expect(HeartRateSnapshot(dictionary: snapshot.dictionary) == snapshot)
    }

    @Test(arguments: [1, 72, 250])
    func roundTripsMeasuredReadings(value: Int) throws {
        let snapshot = HeartRateSnapshot(
            sentAt: sentAt,
            status: .failed(.strapUnreachable),
            latestReading: .measured(try bpm(value: value), measuredAt: measuredAt),
            saveStatus: .saving
        )

        #expect(HeartRateSnapshot(dictionary: snapshot.dictionary) == snapshot)
    }

    @Test
    func ignoresKeysItDoesNotKnow() {
        var dictionary = validDictionary()
        dictionary["addedLater"] = "anything"

        #expect(HeartRateSnapshot(dictionary: dictionary) != nil)
    }

    @Test
    func ignoresAFailureWhenTheStatusIsNotFailed() {
        var dictionary = validDictionary()
        dictionary["failure"] = "connectionLost"

        #expect(HeartRateSnapshot(dictionary: dictionary)?.status == .receiving)
    }

    @Test
    func readingReportsWhenItWasMeasured() throws {
        #expect(
            HeartRateReading.measured(try bpm(value: 72), measuredAt: measuredAt).measuredAt
                == measuredAt
        )
        #expect(
            HeartRateReading.unavailable(.zeroBeatsPerMinute, measuredAt: measuredAt)
                .measuredAt == measuredAt
        )
    }
}

/// One way to break a well-formed snapshot dictionary.
struct Malformation: CustomTestStringConvertible, Sendable {
    let testDescription: String
    let apply: @Sendable (inout [String: Any]) -> Void

    init(
        testDescription: String,
        apply: @escaping @Sendable (inout [String: Any]) -> Void
    ) {
        self.testDescription = testDescription
        self.apply = apply
    }

    /// Sets `key` in the snapshot's `latestReading` dictionary.
    static func reading(
        testDescription: String,
        key: String,
        value: Any?
    ) -> Malformation {
        let value = UncheckedSendable(value: value)
        return Malformation(testDescription: testDescription) { dictionary in
            guard var reading = dictionary["latestReading"] as? [String: Any] else {
                return
            }

            reading[key] = value.value
            dictionary["latestReading"] = reading
        }
    }

    /// Sets `key` in the snapshot dictionary.
    static func snapshot(
        testDescription: String,
        key: String,
        value: Any?
    ) -> Malformation {
        let value = UncheckedSendable(value: value)
        return Malformation(testDescription: testDescription) { dictionary in
            dictionary[key] = value.value
        }
    }
}

/// Carries a test's fixed property-list value into a `@Sendable` closure.
/// The values are literals that nothing mutates.
struct UncheckedSendable: @unchecked Sendable {
    let value: Any?

    init(value: Any?) {
        self.value = value
    }
}

struct HeartRateSnapshotDecodingTests {
    @Test
    func theUnbrokenDictionaryDecodes() {
        #expect(HeartRateSnapshot(dictionary: validDictionary()) != nil)
    }

    @Test(arguments: [
        // Missing keys.
        Malformation.snapshot(testDescription: "no version", key: "version", value: nil),
        .snapshot(testDescription: "no kind", key: "kind", value: nil),
        .snapshot(testDescription: "no sentAt", key: "sentAt", value: nil),
        .snapshot(testDescription: "no status", key: "status", value: nil),
        .reading(testDescription: "no reading kind", key: "kind", value: nil),
        .reading(testDescription: "no measuredAt", key: "measuredAt", value: nil),
        .reading(testDescription: "no bpm", key: "bpm", value: nil),

        // Wrong types.
        .snapshot(testDescription: "version as a string", key: "version", value: "1"),
        .snapshot(testDescription: "kind as a number", key: "kind", value: 1),
        .snapshot(testDescription: "sentAt as a string", key: "sentAt", value: "1794000010"),
        .snapshot(testDescription: "sentAt as a date", key: "sentAt", value: Date(timeIntervalSince1970: 0)),
        .snapshot(testDescription: "status as a number", key: "status", value: 1),
        .snapshot(testDescription: "latestReading as a string", key: "latestReading", value: "72"),
        .snapshot(testDescription: "latestReading as an array", key: "latestReading", value: [72]),
        .reading(testDescription: "bpm as a string", key: "bpm", value: "72"),
        .reading(testDescription: "bpm as a fraction", key: "bpm", value: 72.5),
        .reading(testDescription: "measuredAt as a string", key: "measuredAt", value: "1794000009.5"),

        // Unknown values.
        .snapshot(testDescription: "an older version", key: "version", value: 0),
        .snapshot(testDescription: "a newer version", key: "version", value: 2),
        .snapshot(testDescription: "another kind of message", key: "kind", value: "startSession"),
        .snapshot(testDescription: "an unknown status", key: "status", value: "connecting"),
        .reading(testDescription: "an unknown reading kind", key: "kind", value: "estimated"),

        // Values out of range.
        .reading(testDescription: "bpm of 0", key: "bpm", value: 0),
        .reading(testDescription: "bpm of 251", key: "bpm", value: 251),
        .reading(testDescription: "negative bpm", key: "bpm", value: -72),
        .snapshot(testDescription: "sentAt not a number", key: "sentAt", value: Double.nan),
        .snapshot(testDescription: "sentAt infinite", key: "sentAt", value: Double.infinity),
        .reading(testDescription: "measuredAt infinite", key: "measuredAt", value: -Double.infinity),
    ])
    func rejects(malformation: Malformation) {
        var dictionary = validDictionary()
        malformation.apply(&dictionary)

        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)
    }

    @Test
    func rejectsAFailedStatusWithoutAFailure() {
        var dictionary = validDictionary()
        dictionary["status"] = "failed"

        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)
    }

    @Test
    func rejectsAnUnknownFailure() {
        var dictionary = validDictionary()
        dictionary["status"] = "failed"
        dictionary["failure"] = "strapOnFire"

        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)
    }

    @Test
    func rejectsASaveStatusItDoesNotKnow() {
        var dictionary = validDictionary()
        dictionary["saveStatus"] = "paused"
        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)

        dictionary["saveStatus"] = true
        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)
    }

    @Test
    func rejectsAnUnavailableReadingWithoutAKnownReason() {
        var dictionary = validDictionary()
        dictionary["latestReading"] = [
            "kind": "unavailable",
            "reason": "sensorAsleep",
            "measuredAt": 1_794_000_009.5,
        ] as [String: Any]

        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)

        dictionary["latestReading"] = [
            "kind": "unavailable",
            "measuredAt": 1_794_000_009.5,
        ] as [String: Any]

        #expect(HeartRateSnapshot(dictionary: dictionary) == nil)
    }

    @Test
    func rejectsAnEmptyDictionary() {
        #expect(HeartRateSnapshot(dictionary: [:]) == nil)
    }
}

/// Debug and profile builds' label on each message, beside the snapshot.
struct HeartRateSourceMessageTests {
    @Test(arguments: [HeartRateSource.strap, .demo])
    func readsEachSource(source: HeartRateSource) {
        var message = validDictionary()
        message[HeartRateSource.messageKey] = source.rawValue
        #expect(HeartRateSource(message: message) == source)
    }

    @Test(arguments: [nil, 1, "simulator"] as [Any?])
    func readsNoneFromAMissingOrUnknownSource(value: Any?) {
        var message = validDictionary()
        message[HeartRateSource.messageKey] = value
        #expect(HeartRateSource(message: message) == nil)
    }

    /// The snapshot itself ignores the label, as release builds do.
    @Test func leavesTheSnapshotAsItIs() {
        var message = validDictionary()
        message[HeartRateSource.messageKey] = HeartRateSource.demo.rawValue
        #expect(HeartRateSnapshot(dictionary: message) == HeartRateSnapshot(dictionary: validDictionary()))
    }
}
