# PulseLink hazards

A lightweight hazard table: what could go wrong for someone relying on
the heart rate PulseLink shows, what would cause it, and what the app does
about it. It mirrors how teams building regulated medical apps think about
risk, without claiming any compliance. PulseLink is for learning and
fitness use only, and is not a medical device.

Each mitigation names the code that does it and the test that proves it,
so the table can be checked rather than trusted. "Remaining risk" says
what the mitigation doesn't cover, and which milestone, if any, would.

Paths are relative to the repository root.

## Wrong or misleading readings

| Hazard | Causes | Mitigations | Remaining risk |
|---|---|---|---|
| **An old heart rate looks current** | The strap stops sending without disconnecting; the link stalls; the app was in the background | The phone marks a reading stale 10 seconds after its own timestamp, even while the strap still counts as connected (`LiveHeartRateCubit.staleAfter`). The screen then says "Last reading N beats per minute, out of date" and hides the skin-contact chip, whose status is out of date too. The watch judges staleness itself, by its own clock, with the same 10 seconds (`WatchHeartRateDisplay.staleAfter`), so a dead link to the phone can't leave a reading looking live. Tests: `test/blocs/live_heart_rate_cubit_test.dart` ("marks the reading stale 10 s after its timestamp", "measures age from the sample timestamp, not arrival time"), `ios/PulseLinkWatchTests/WatchHeartRateDisplayTests.swift` (`marksAReadingStaleFromTenSeconds`) | Up to 10 seconds of a reading that's older than it looks. A regulated team would justify the threshold with a clinician |
| **The phone's and watch's clocks disagree,** keeping a reading fresh too long | The watch's clock runs behind the phone's, so a reading looks newer than it is | A timestamp ahead of the clock that judges it counts as just measured, so it still goes stale 10 seconds after it arrives. Tests: "a sample stamped in the future goes stale 10 s after it arrives" (phone), `treatsAReadingFromThePhonesFutureAsFresh` (watch) | A clock that runs ahead makes readings go stale early, which is the safe direction. No bound on the skew is stated or tested |
| **An impossible heart rate is shown** | A corrupt packet; a sensor fault; a strap reporting 0 when it can't measure | Raw bytes are parsed in one place, which never throws: a malformed packet is rejected with a reason, not turned into a wrong number (`lib/domain/heart_rate_measurement_parser.dart`). A bpm exists only from 1 to 250 (`BeatsPerMinute.tryFrom`), so 0 or 65535 can't be shown or sent to the watch; the watch's decoder applies the same range. A strap reporting 0 shows as unavailable instead. Tests: `test/domain/heart_rate_measurement_parser_test.dart`, `test/domain/beats_per_minute_test.dart`, `ios/RunnerTests/HeartRateSnapshotTests.swift` (`rejectsImplausibleValues`) | A wrong value inside 1-250 (a poorly worn strap reading high, say) looks like any other. Only the strap can catch that |
| **A heart rate is shown when the strap can't sense one** | The strap is loose or dry | When the strap reports no skin contact, the screen shows a "No skin contact" chip instead of a bpm (`HeartRateUnavailableReason.noSkinContact`). Tests: `test/ui/live_heart_rate_screen_test.dart` | Straps that don't report contact can't be checked; the screen doesn't claim they have contact either |
| **Simulated data is mistaken for a real heart rate** | Demo mode left on; debug tooling reaching a release build | Release builds contain no demo code: it lives in `debug_*.dart` files and `debug/` folders that only the debug app reaches, and the pre-merge checks search the compiled release apps for it (`.claude/skills/pre-merge-checks/check_release_binary.py`). In debug builds, the phone shows a Demo badge, on the live screen and on any history that includes demo data, and the watch tags demo data. The demo label itself is debug-only: `HeartRateSource` lives in a debug folder, and the watch's label travels only in Swift compiled with `DEMO_DATA` (Debug and Profile), which the release-preview check also looks for in the binaries | None in release builds |
| **The watch shows a half-understood message** | A corrupt or unexpected message from the phone | The watch decodes each message completely or not at all: a malformed one is rejected and nothing from it is shown, and an older snapshot never replaces a newer one. Tests: `ios/RunnerTests/HeartRateSnapshotTests.swift` (`rejects`, `rejectsAnUnknownFailure` and others), `ios/PulseLinkWatchTests/PhoneConnectionTests.swift` (`ignoresAnOlderSnapshot`) | None known |
| **The app connects to someone else's strap** | Two straps of the same model nearby share a name, and the picker shows names | The picker lists each strap it finds by name, and the user picks one; nothing connects automatically | **Open.** Two identical straps can't be told apart. Showing signal strength, or remembering the strap (Milestone 7), would help |

## Losing the heart rate without knowing

| Hazard | Causes | Mitigations | Remaining risk |
|---|---|---|---|
| **The strap drops, and the screen doesn't say so** | Out of range; the strap's battery; iOS restarting Bluetooth | A dropped strap shows "Strap disconnected" with advice and Try again at once, and the old reading is never shown after it. When iOS restarts Bluetooth, the drop is reported too, rather than left as a silent stall. Tests: `test/blocs/live_heart_rate_cubit_test.dart` ("shows why straight away, and the old reading never goes stale later") | **No automatic reconnect:** the user taps Try again. Milestone 7 adds reconnecting with backoff |
| **Connecting hangs with no answer** | The strap is out of range or busy with another device | Connecting gives up after 10 seconds on both platforms (`StrapConnection.connectTimeoutNanoseconds`, `LeConnection.CONNECT_TIMEOUT_MILLIS`), and each Android Bluetooth operation after 5 seconds (`LeConnection.OPERATION_TIMEOUT_MILLIS`). The failure is shown with advice, and the picker's tips say a strap connects to one device at a time | None known |
| **Bluetooth off or no permission leaves a blank screen** | The user turned Bluetooth off or denied access | Each case is a typed problem shown with advice, and denied permission gets an Open Settings button (`lib/domain/bluetooth_problem.dart`). Tests: `test/ui/problem_view_test.dart` | None known |
| **The watch shows the phone's last state after losing the phone** | The phone is out of range, off, or the app was closed | The watch says "iPhone not reachable" once the phone has been out of reach for 5 seconds, and its readings go stale by its own clock regardless (`WatchHeartRateDisplay.unreachableGrace`). Tests: `ios/PulseLinkWatchTests/PhoneConnectionTests.swift` | Up to 5 seconds unannounced, traded for no false alarms when the connection blips. A regulated team would agree that delay with a clinician |
| **Heart rate stops while the phone is locked or the app is in the background** | Neither platform keeps Bluetooth running for the app in the background yet | The reading goes stale and says so, on the phone and the watch, so a stopped stream never looks live. The changelog lists it as a known limitation | **Open.** Milestone 7 adds iOS's background Bluetooth mode and Android's foreground service |
| **The strap's battery runs out unexpectedly** | A low battery | The screen shows the strap's battery level when the strap reports it | No warning at a low level. The drop itself is handled as above |

## Faults in the app

| Hazard | Causes | Mitigations | Remaining risk |
|---|---|---|---|
| **A bug crashes the app or fails silently** | A programmer error | Lint rules ban assertions, catch-all switches and ignored results in Dart, Swift and Kotlin, so whole classes of runtime failure can't be written. Expected failures are typed results every caller must handle. Anything uncaught reaches `UncaughtErrorReporter`, and caught errors that shouldn't happen go through `TrackerService` and the native `ErrorTracker`s. The project's rules require a test with a failing dependency for every cleanup path | Reports only go to the device's logs: no crash reporting service is connected yet, so a crash in the field would go unseen |
| **Personal information ends up in logs or reports** | An error message or value containing it is logged | Errors and values pass through redaction before they're logged (`redactedValue` in `lib/data/tracker_service.dart`) | **Open.** Redaction is a placeholder that removes nothing yet; it must before a crash reporting service is connected |

## Not yet applicable

- **A recorded session is lost on a crash,** or saved with gaps that look
  like real readings. There are no sessions until Milestone 9, which should
  add this table's rows for them: writing samples as they arrive, and
  marking gaps as gaps.
- **The watch's start and stop buttons act on the wrong session, or don't
  act at all.** Also Milestone 9.

## What a regulated team would add

- Trace each hazard to requirements, and each mitigation to its
  verification, with signed evidence of manual tests on real hardware
  ([`docs/test-plan.md`](test-plan.md) lists them, but runs aren't
  recorded).
- Rate each hazard's severity and likelihood before and after mitigation,
  and agree what's acceptable.
- State and test the maximum delay from the strap to the watch, and a
  bound on clock skew between phone and watch.
- Review the thresholds (10 seconds stale, 5 seconds unreachable) with a
  clinician.
- Revisit this table with every change that touches readings, connection
  or the watch, as part of review.
