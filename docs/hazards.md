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
| **A gap in the history looks like readings** | The strap was out of range, loose or off; PulseLink was in the background or closed; a chart draws a line from one reading to the next | More than 10 seconds with no heart rate is a gap (`readingGapThreshold` in `lib/domain/heart_rate_history.dart`), even while the strap keeps sending without one. The chart draws nothing across it but shading, and lists it with its times, and its reason if one was stored, including a gap that starts before the range shown or ends after it. Day and Week, drawn by the minute, split a minute at any gap inside it, so they show the same gaps. If the history can't be read, the screen says so rather than looking empty. Tests: `test/domain/heart_rate_history_test.dart`, `test/data/drift/drift_reading_store_test.dart` ("splits a minute at a gap of more than 10 seconds", "counts time with no heart rate as a gap, even while the strap is sending"), `test/blocs/readings_chart_cubit_test.dart` ("shows a gap that crosses an edge on both sides of it, with why"), `test/ui/history_screen_test.dart` | Gaps of up to 10 seconds are drawn over. Time since the newest stored reading is left blank but not listed until another arrives, as is time before the oldest. A range with no readings at all says so, without the reason. In a week, a short gap is too narrow to see, though it's still listed. Not every reason is known: after a crash, say, the list only says there was no heart rate |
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

## Losing stored readings

| Hazard | Causes | Mitigations | Remaining risk |
|---|---|---|---|
| **Readings stop being saved, and nobody notices** | The phone is out of storage; the database or its key can't be read; a bug | Every save returns a typed result, and `ReadingRecorder` keeps trying after any failure, a bug included. From the first failure, a banner says that readings aren't being saved, since when and why. If it's dismissed, it comes back when things get worse, or after an hour. The watch says "Not saving on iPhone". Tests: `test/data/reading_recorder_test.dart`, `test/blocs/storage_warning_cubit_test.dart`, `test/ui/storage_warning_banner_test.dart`, `ios/PulseLinkWatchTests/WatchHeartRateDisplayTests.swift` (`showsNotSavingWhileThePhoneCantSaveWithTheHeartRateStillCurrent`) | The banner is only on the Live tab, and there's no notification, so it's seen only when the user looks |
| **A heart rate on screen is taken to be saved** | The live screen shows each reading as it arrives, without waiting for it to be stored | On purpose: a failing database must never stop the live heart rate. What isn't stored waits in memory, up to 4 hours of it, and is stored in order once saving works. While it waits, the banner gives the time that saving stopped, and says so once the earliest readings will soon be, or are being, lost. Tests: `test/data/unsaved_queue_test.dart`, `test/data/reading_recorder_test.dart` ("drops the oldest past the limit, never one being stored, and says so once") | Past 4 hours, the earliest waiting readings are lost, and show as a gap |
| **Waiting readings are lost when the app dies** | A crash, or the phone closing the app, while saving is behind | While saving works, each reading is stored as it arrives, so at most the one being stored is lost. Each save is one transaction, so a crash never leaves half of one. When the app leaves the screen, it tries to save at once. Tests: `test/data/drift/drift_reading_store_test.dart` ("stores all or none"), `test/data/reading_recorder_test.dart` ("tries at once when asked, once 5 seconds have passed") | **Accepted.** Everything waiting is lost, up to 4 hours of it, and shows as a gap. Writing the queue to a file would put readings outside the encrypted database, and wouldn't help on a full phone |
| **The phone runs out of storage** | Photos, other apps; to a small degree, PulseLink's own 30 days of readings | Under 500 MB free, a banner suggests freeing space before anything is lost (`LowStorageMonitor`). When a reading doesn't fit, the store deletes the oldest hour of readings and tries again, using space it set aside for that, and never deletes more than that until a reading is stored again. Readings over 30 days old are deleted, so the store can't grow without limit. Tests: `test/data/low_storage_monitor_test.dart`, `test/data/reading_retention_test.dart`, `test/data/drift/drift_reading_store_test.dart` ("deletes only one batch for readings that still do not fit, until one is stored") | The oldest readings are deleted to make room without telling the user; only the log notes it. If storing keeps succeeding and failing by turns, that can happen again and again |

## Faults in the app

| Hazard | Causes | Mitigations | Remaining risk |
|---|---|---|---|
| **A bug crashes the app or fails silently** | A programmer error | Lint rules ban assertions, catch-all switches and ignored results in Dart, Swift and Kotlin, so whole classes of runtime failure can't be written. Expected failures are typed results every caller must handle. Anything uncaught reaches `UncaughtErrorReporter`, and caught errors that shouldn't happen go through `TrackerService` and the native `ErrorTracker`s. The project's rules require a test with a failing dependency for every cleanup path | Reports only go to the device's logs: no crash reporting service is connected yet, so a crash in the field would go unseen |
| **Personal information ends up in logs or reports** | An error message or value containing it is logged | Errors and values pass through redaction before they're logged (`redactedValue` in `lib/data/tracker_service.dart`) | **Open.** Redaction is a placeholder that removes nothing yet; it must before a crash reporting service is connected |

## Not yet applicable

- **A recorded session is lost on a crash,** or saved with gaps that look
  like real readings. There are no sessions until Milestone 11, which should
  add this table's rows for them.
- **The watch's start and stop buttons act on the wrong session, or don't
  act at all.** Also Milestone 11.

## What a regulated team would add

- Trace each hazard to requirements, and each mitigation to its
  verification, with signed evidence of manual tests on real hardware
  ([`docs/test-plan.md`](test-plan.md) lists them, but runs aren't
  recorded).
- Rate each hazard's severity and likelihood before and after mitigation,
  and agree what's acceptable.
- State and test the maximum delay from the strap to the watch, and a
  bound on clock skew between phone and watch.
- Review the thresholds (10 seconds stale or a gap, 5 seconds unreachable)
  with a clinician.
- Revisit this table with every change that touches readings, connection
  or the watch, as part of review.
