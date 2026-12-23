// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import SwiftUI

/// The watch's heart-rate screen for one `WatchHeartRateDisplay`. The words
/// match the phone app's live screen, and come from Localizable.xcstrings,
/// through the symbols Xcode generates from it, such as `.noStrapTitle`.
struct HeartRateScreen: View {
    let display: WatchHeartRateDisplay

    #if DEMO_DATA
    /// Where the heart rate comes from, or nil if the phone hasn't said.
    /// Debug and profile builds only.
    var heartRateSource: HeartRateSource?
    #endif

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if display.showsPhoneNotReachable {
                    Label(.phoneNotReachable, systemImage: "iphone.slash")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                #if DEMO_DATA
                if let heartRateSource {
                    SourceTag(source: heartRateSource)
                }
                #endif

                Readout(readout: display.readout)
                StatusLines(status: display.status)

                if display.showsNotSaving {
                    Label(.notSavingOnPhone, systemImage: "externaldrive.badge.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
        }
    }
}

#if DEMO_DATA
/// "Demo" in demo mode, and nothing for a strap, as on the phone. Debug and
/// profile builds only.
private struct SourceTag: View {
    let source: HeartRateSource

    var body: some View {
        switch source {
        case .demo:
            // Not in the string catalog: that ships in release builds, which
            // never mention demo data.
            Text(verbatim: "Demo")
                .font(.caption2)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())

        case .strap:
            EmptyView()
        }
    }
}
#endif

private struct Readout: View {
    let readout: WatchReadout

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: number)
                .font(.system(size: 48, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(.beatsPerMinuteUnit)
                .font(.title3)
        }
        .foregroundStyle(isOutOfDate ? .secondary : .primary)
        .opacity(isOutOfDate ? 0.5 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var number: String {
        switch readout {
        case .none:
            return String(localized: .noBeatsPerMinute)

        case .current(let beatsPerMinute),
             .outOfDate(let beatsPerMinute):
            return String(beatsPerMinute.value)
        }
    }

    private var isOutOfDate: Bool {
        switch readout {
        case .outOfDate:
            return true

        case .none,
             .current:
            return false
        }
    }

    private var accessibilityLabel: LocalizedStringResource {
        switch readout {
        case .none:
            return .noHeartRateLabel

        case .current(let beatsPerMinute):
            return .beatsPerMinuteLabel(beatsPerMinute: beatsPerMinute.value)

        case .outOfDate(let beatsPerMinute):
            return .staleBeatsPerMinuteLabel(beatsPerMinute: beatsPerMinute.value)
        }
    }
}

private struct StatusLines: View {
    let status: WatchStatus

    var body: some View {
        switch status {
        case .noSnapshotYet:
            Text(.openOnPhone)
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .noStrap:
            Text(.noStrapTitle)
                .font(.footnote)
            Text(.pickStrapOnPhone)
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .waiting(let lastReadingAt):
            Text(.waitingForData)
                .font(.footnote)
            if let lastReadingAt {
                LastReading(at: lastReadingAt, isProblem: false)
            }

        case .updated(let measuredAt):
            Text(.updatedAt(time: Self.time(date: measuredAt)))
                .font(.footnote)

        case .unavailable(let reason, let measuredAt):
            UnavailableReason(reason: reason)
            Text(.updatedAt(time: Self.time(date: measuredAt)))
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .noDataFromStrap(let lastReadingAt):
            Label(.noDataFromStrap, systemImage: "antenna.radiowaves.left.and.right.slash")
                .font(.footnote)
                .foregroundStyle(.red)
            LastReading(at: lastReadingAt, isProblem: true)

        case .failed(let failure, let lastReadingAt):
            Text(Self.title(failure: failure))
                .font(.footnote)
                .foregroundStyle(.red)
            if let lastReadingAt {
                LastReading(at: lastReadingAt, isProblem: true)
            }
        }
    }

    /// A time with seconds, such as "10:04:31 AM", like the phone's.
    static func time(date: Date) -> String {
        date.formatted(date: .omitted, time: .standard)
    }

    /// The phone's title for each failure.
    private static func title(failure: StrapConnectionFailure) -> LocalizedStringResource {
        switch failure {
        case .bluetooth(.off):
            return .bluetoothOffTitle

        case .bluetooth(.unavailable):
            return .bluetoothUnavailableTitle

        case .bluetooth(.permissionDenied):
            return .bluetoothPermissionTitle

        case .strapUnreachable:
            return .strapUnreachableTitle

        case .notAHeartRateStrap:
            return .notAHeartRateStrapTitle

        case .connectionLost:
            return .strapDisconnectedTitle
        }
    }
}

private struct LastReading: View {
    let at: Date
    let isProblem: Bool

    var body: some View {
        Text(.lastReadingAt(time: StatusLines.time(date: at)))
            .font(.caption2)
            .foregroundStyle(isProblem ? .red : .secondary)
    }
}

/// Why a fresh sample has no heart rate, worded and coloured as on the
/// phone: a bpm of 0 is information, the others are problems.
private struct UnavailableReason: View {
    let reason: HeartRateUnavailableReason

    var body: some View {
        switch reason {
        case .noSkinContact:
            Text(.noSkinContact)
                .font(.footnote)
                .foregroundStyle(.red)

        case .zeroBeatsPerMinute:
            Text(.connectedNoHeartRateYet)
                .font(.footnote)

        case .implausibleBeatsPerMinute:
            Text(.readingOutOfRange)
                .font(.footnote)
                .foregroundStyle(.red)
        }
    }
}

// MARK: - Previews

// Debug builds only, previews and their helpers alike, so none of it ships
// in a release build. See "SwiftUI previews" in CLAUDE.md.
#if DEBUG
private let previewNow = Date()

private func previewDisplay(
    status: HeartRateStatus,
    reading: HeartRateReading?,
    phoneUnreachableSince: Date? = nil,
    saveStatus: ReadingsSaveStatus = .saving
) -> WatchHeartRateDisplay {
    WatchHeartRateDisplay(
        snapshot: HeartRateSnapshot(
            sentAt: previewNow,
            status: status,
            latestReading: reading,
            saveStatus: saveStatus
        ),
        phoneUnreachableSince: phoneUnreachableSince,
        now: previewNow
    )
}

private func previewMeasured(
    value: Int,
    secondsAgo: TimeInterval
) -> HeartRateReading? {
    BeatsPerMinute(value: value).map { .measured($0, measuredAt: previewNow.addingTimeInterval(-secondsAgo)) }
}

#Preview("No strap") {
    HeartRateScreen(display: previewDisplay(status: .noStrap, reading: nil))
}

#Preview("Live") {
    HeartRateScreen(display: previewDisplay(status: .receiving, reading: previewMeasured(value: 72, secondsAgo: 1)))
}

#Preview("Demo") {
    HeartRateScreen(
        display: previewDisplay(status: .receiving, reading: previewMeasured(value: 72, secondsAgo: 1)),
        heartRateSource: .demo
    )
}

#Preview("Stale") {
    HeartRateScreen(display: previewDisplay(status: .receiving, reading: previewMeasured(value: 72, secondsAgo: 30)))
}

#Preview("No skin contact") {
    HeartRateScreen(
        display: previewDisplay(
            status: .receiving,
            reading: .unavailable(.noSkinContact, measuredAt: previewNow)
        )
    )
}

#Preview("Strap disconnected") {
    HeartRateScreen(
        display: previewDisplay(status: .failed(.connectionLost), reading: previewMeasured(value: 72, secondsAgo: 20))
    )
}

#Preview("Not saving") {
    HeartRateScreen(
        display: previewDisplay(
            status: .receiving,
            reading: previewMeasured(value: 72, secondsAgo: 1),
            saveStatus: .notSaving
        )
    )
}

#Preview("iPhone not reachable") {
    HeartRateScreen(
        display: previewDisplay(
            status: .receiving,
            reading: previewMeasured(value: 72, secondsAgo: 40),
            phoneUnreachableSince: previewNow.addingTimeInterval(-30)
        )
    )
}

#Preview("Never heard from the phone") {
    HeartRateScreen(display: WatchHeartRateDisplay(snapshot: nil, phoneUnreachableSince: nil, now: previewNow))
}
#endif
