// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Foundation
import Testing

@testable import PulseLinkWatch

/// The compiler checks that every string the app uses is in
/// Localizable.xcstrings. These check what it can't: that the catalog is in
/// the app, and that values and plurals land where they should.
struct WatchStringsTests {
    /// The English text, whatever language the simulator is set to.
    private func english(resource: LocalizedStringResource) -> String {
        var resource = resource
        resource.locale = Locale(identifier: "en_US")
        return String(localized: resource)
    }

    @Test
    func showsTheCatalogsTextRatherThanItsKeys() {
        #expect(english(resource: .noStrapTitle) == "No strap connected")
        #expect(english(resource: .noBeatsPerMinute) == "--")
    }

    @Test
    func fillsInTheTime() {
        #expect(english(resource: .updatedAt(time: "10:04:31 AM")) == "Updated 10:04:31 AM")
        #expect(english(resource: .lastReadingAt(time: "10:04:31 AM")) == "Last reading 10:04:31 AM")
    }

    @Test(arguments: [
        (1, "1 beat per minute"),
        (72, "72 beats per minute"),
    ])
    func saysTheHeartRateForVoiceOver(
        value: Int,
        expected: String
    ) {
        #expect(english(resource: .beatsPerMinuteLabel(beatsPerMinute: value)) == expected)
        #expect(
            english(resource: .staleBeatsPerMinuteLabel(beatsPerMinute: value))
                == "Last reading \(expected), out of date"
        )
    }
}
