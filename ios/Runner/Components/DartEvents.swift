// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import Flutter

/// Sends events to Dart through a Pigeon event sink, from any thread.
///
/// Flutter only accepts events on the main thread, so this holds the sink
/// there and is `@MainActor`. Code running elsewhere, such as on
/// `BleActor`, calls `send(event:)`, which hops to the main thread at the
/// last moment. The hop is `DispatchQueue.main.async`, which runs blocks in
/// the order they were queued, so Dart gets events in the order they were
/// sent: a disconnect never overtakes the heart rate before it.
///
/// Pigeon's event types aren't `Sendable` (some hold Flutter objects), so
/// `send` takes a closure that builds the event on the main thread, from
/// `Sendable` values it captures.
@MainActor
final class DartEvents<Event> {
    /// Where events go while Dart is listening; nil otherwise.
    private var sink: PigeonEventSink<Event>?

    /// `nonisolated` so a type with no actor isolation, such as a Pigeon
    /// stream handler, can create one. It sets up nothing that needs the
    /// main thread.
    nonisolated init() {}

    /// Dart started listening: send events to `sink` from now on.
    func startSending(to sink: PigeonEventSink<Event>) {
        self.sink = sink
    }

    /// Dart stopped listening: drop events from now on, including ones
    /// already on their way.
    func stopSending() {
        sink = nil
    }

    /// Sends the event `event` builds, on the main thread, after the events
    /// sent before it. Dropped if Dart isn't listening by then.
    nonisolated func send(event: @escaping @Sendable @MainActor () -> Event) {
        DispatchQueue.main.async {
            // The main queue runs on the main thread, so this can't fail.
            MainActor.assumeIsolated {
                self.sink?.success(event())
            }
        }
    }
}
