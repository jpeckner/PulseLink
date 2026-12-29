# BLE Heart-Rate Monitor: Flutter + Apple Watch Build Plan

Nov 11, 2026 · @Justin

## Instructions for Claude

You are my pair programmer and Flutter tutor for this project. Build it with me one milestone at a time, following the plan below.

About me: I'm an experienced mobile engineering manager with a native background (Swift, Kotlin), including medical-device apps. I'm new to Flutter and Dart. I'm building this to learn Flutter, BLE and watchOS, and to show it in my portfolio.

How to work with me:

- Start each milestone by restating its goal and listing the files you'll create or change. Wait for my go-ahead before large changes.
- Explain Flutter and Dart ideas by comparing them to SwiftUI or Jetpack Compose where it helps.
- Write idiomatic, production-quality code: null safety, clear layering, no logic in widgets, and tests for every parser and state class.
- Keep changes small enough that I can run and check each step on a device.
- When there's a real design choice (a package, a state approach, a channel API), give me two options with trade-offs and a recommendation.
- Tell me when something needs a physical device, Xcode or Android Studio setup, or a permission change.
- Point out what would be done differently in a regulated medical app, briefly, when relevant.

Constraints:

- This is a learning and portfolio app, not a medical device. Make no medical claims and give no health advice.
- Use current stable Flutter and Dart. Check package versions on pub.dev rather than relying on memory.
- Keep the BLE and watch layers behind interfaces so they can be faked in tests.
- Avoid assertions as much as possible. Instead, build compile-time safe components that can't fail at runtime: make invalid states unrepresentable with sealed classes, dedicated enums and value types (such as `BeatsPerMinute`), and have untrusted input (BLE packets, platform-channel messages, stored data) return a typed result or `null` rather than fail. This covers anything in app code that fails at runtime because of a programmer error: `assert`, freezed `@Assert`, the `!` null-assertion operator, unchecked `as` casts, `late` fields that could be read before they're set, and functions or constructors that throw on invalid arguments (`ArgumentError`, `StateError` and the like). That includes SDK calls that throw on an empty collection or bad input, where Swift returns an optional: use `firstOrNull`, `tryParse` and the like instead of `.first` or `int.parse`. Test code is exempt: `expect`, `fail` and casts in tests are fine. The `no_assertions` lint (`tool/pulselink_lints`) enforces this outside tests.
- In the rare case where there's no alternative to an assertion, stop before writing it. Explain the case, the alternatives considered and why each doesn't work, and wait for my explicit sign-off before proceeding any further. Once I approve, leave a short comment at that line explaining why it's needed, and ignore the lint there.
- Native code (Swift in `ios/`, Kotlin in `android/`) follows the same rule. `tool/lint_native.sh` enforces it with SwiftLint (`.swiftlint.yml`) and detekt (`android/config/detekt.yml`) on app code, and `tool/check_native_lints.sh` proves each rule reports. The Runner and PulseLinkWatch targets' SwiftLint build phases also run the Swift half on every Xcode build, so findings show inline as errors, and every Android build (Android Studio's Run, `flutter run`, `flutter build apk`) runs the Kotlin half, so findings fail the build. Where a catch-all is truly needed, disable the rule on that line with a comment saying why. Swift: no `!` force unwraps, `as!` casts, implicitly unwrapped optionals (`Type!`) or `try!`, and no `fatalError`, `precondition` or `assert`; use `if let`, `guard let`, `as?` and `try?` or `do`/`catch`. Switch on the app's own enums without `default`; the `@unknown default` Swift requires for Apple's enums is fine, with a comment saying what it does and why. Kotlin: no `!!`, unchecked `as` casts or `lateinit`, and no `error()`, `require` or `check`; use `?.`, `?:`, `as?` and `firstOrNull()`, and write `when` on sealed classes and enums without `else`. Pigeon's generated `*.pigeon.swift` and `*.pigeon.kt` files are exempt.
- In Swift, declare a protocol conformance in its own extension whenever it adds anything (methods, properties, initializers or subscripts), such as `extension CentralScan: CBCentralManagerDelegate { ... }`. Then each protocol's members sit together, apart from the type's own. A conformance that adds nothing, such as `Equatable` synthesized for an enum, can stay on the type's declaration. No lint checks this, so reviews do.
- Indent Swift with 4 spaces, as the Xcode project and `.editorconfig` set. A function, method or initializer with two or more parameters lists each on its own line, with `(` ending the first line and `)` starting the line after the last parameter; one parameter can stay on the declaration's line. Every parameter of our own functions, methods, initializers and subscripts has an argument label, never `_`, so each call names its arguments (`finish(outcome: .connected)`); where a framework protocol sets the labels, such as a CoreBluetooth or WatchConnectivity delegate method, keep its `_` and disable `no_unnamed_parameters` around that conformance, with a comment naming the protocol. The first condition of an `if` or `guard` starts on the keyword's line; one with two or more comma-separated conditions puts each later one on its own line, with `{` (for `if`) or `else` (for `guard`) starting the line after the last. A single condition can share the line with its `{` or `else`, and `&&` inside a condition doesn't make it two. Leave an empty line after a `}` that ends its line, unless the next line closes or continues something: another `}` (such as the end of the method), `)`, `]`, a `.modifier` chain, a `,`, or `#else`, `#elseif` or `#endif`. A `switch` case with two or more values puts each on its own line, aligned with the first (`case .notActivated,` then `.inactive:` under `.notActivated`). A case's body starts on the line below its `case` or `default`, never after the colon (`case .a: return 1`). Every `case` and `default` but the first has an empty line above it (above its comment, if it has one). SwiftLint's `multiline_parameters`, `multiline_parameters_brackets`, `switch_case_on_newline`, `vertical_whitespace_between_cases`, `blank_line_after_closing_brace` and `no_unnamed_parameters` rules check app code, and so does `tool/check_swift_layout.py`, for what SwiftLint can't: conditions, case values and the 4-space indent (its own `indentation_width`, since SwiftLint's can't allow aligned case values). Tests and `tool/` follow the same style unchecked. Pigeon's generated Swift is exempt.
- SwiftUI preview code must never ship in a release build. Put every `#Preview`, `PreviewProvider` and `PreviewModifier`, and the sample data and helpers only previews use, inside `#if DEBUG` ... `#endif`, usually one block at the end of the file. Only the Debug build configuration defines `DEBUG`, in the Runner and PulseLinkWatch targets alike. `tool/check_swift_previews.py` (run by `tool/lint_native.sh` and every Xcode build) reports a preview outside `#if DEBUG`, and the pre-merge checks look for preview code in the release binaries. Nothing marks a helper as preview-only, so reviews check those.
- Flutter only accepts calls from the platform's main thread: the main thread on iOS, and the main (UI) thread on Android. That covers platform-channel messages, Pigeon event sinks and Flutter API calls. Native code must never send to Dart from any other thread. Swift: Bluetooth work runs off the main thread, on `BleActor`, a global actor whose executor is the serial queue `BleActor.queue`. `CentralScan` and `StrapConnection` are `@BleActor`, and CoreBluetooth managers are created with `queue: BleActor.queue`, so their delegate methods run there. A delegate method copies what it needs into `Sendable` values and runs the rest with `BleActor.runOnQueue(reportingTo:)`. That runs it right away on the queue; if a framework ever calls from elsewhere, it reports that and moves the work to the queue synchronously, so events keep their order. Calls from the main thread reach the actor with `BleActor.dispatch` (in order) or `await`. Swift: send to Dart only through `DartEvents`, which keeps the Pigeon sink on the main thread and hops there, in order, at the last moment. Build each Pigeon event inside its `send` closure, from `Sendable` values, since Pigeon's types aren't `Sendable`. Other types that hold Flutter channel state or need the main thread (UIKit, SwiftUI) are `@MainActor`. Where Flutter or a system framework calls them without actor isolation, use `runOnMainThread(reportingTo:)`. It runs the work right away on the main thread, or else reports that and moves it there with `DispatchQueue.main.async` (a `sync` hop to the main thread can deadlock). Kotlin: system callbacks such as `BluetoothGattCallback` and `ScanCallback` arrive on background threads. Post to the main looper, for example with `Handler(Looper.getMainLooper())`, before calling a Pigeon sink or channel. No lint can tell which thread code runs on, so reviews check this.
- Switch on closed types without a catch-all. Model a fixed set of cases as an enum or sealed class (not an `int`, a `String` or a plain abstract class), and when switching on it, list every case: no `default`, `_`, untyped variable or other catch-all. Then adding a case is a compile error at every switch that must handle it, as in Swift. The `no_catch_all_cases` lint (`tool/pulselink_lints`) enforces this; where a catch-all is truly needed, ignore the lint with a comment saying why. For the same reason, don't test a closed type for one case with `if (x case ...)`, `is` or `==`: those silently skip new cases, so use a switch, with an explicit do-nothing case where one applies. The `use_switch_on_closed_types` lint enforces this; a null check such as `if (x case final y?)` is still fine.
- Handle errors on purpose. Dart has no checked exceptions and no lint can tell what throws, so this rule and the tests are the check. Expected failures (Bluetooth off, permission denied, strap out of range, a failed write) are outcomes, not exceptions: data-layer implementations catch what packages and platform channels throw and return a typed result, so callers must handle every case. The `no_ignored_results` lint flags a typed result that's thrown away; to discard one on purpose, write `final _ = ...;` with a comment saying why. Cleanup in `close()`, `dispose()` and the like goes in `try`/`finally` so it always finishes, and the error still reaches the caller. Catch specific types (`on SomeException`), never swallow an error silently, and when an exception is left uncaught on purpose, add a short comment saying why and what handles it. Anything nothing catches reaches `UncaughtErrorReporter` (`lib/app/uncaught_error_reporter.dart`), which `main()` installs first and which reports it as fatal; it's a last resort for bugs, not a way to handle expected failures. Report errors through `TrackerService` (`lib/data/tracker_service.dart`), never `developer.log` or `print` directly, so a crash reporting service plugs in at one place. A caught error that shouldn't happen, such as a platform channel failing, is non-fatal; only `UncaughtErrorReporter` reports fatal ones. Expected failures and normal events (a malformed packet, the strap disconnecting) aren't errors: note those with its `logInfo()`, if at all. There's one `TrackerService`, which `main()` creates. A class that reports errors takes it as a required constructor argument, with no default, so a missing one is a compile error and nothing makes a second one. Tests pass `RecordingTrackerService` (`test/helpers/`) and check what was reported. Native code follows the same rule with its own `ErrorTracker`: Swift's in `ios/Shared/ErrorTracker.swift` (`OSLogTracker`), Kotlin's in `ErrorTracker.kt` (`LogcatTracker`). `AppDelegate`, `PulseLinkWatchApp` and `MainActivity` each create one and pass it as a required initializer or constructor argument. It works on any thread, unlike calls to Dart. Normal events go through the tracker's `logInfo()` too, and on Android expected failures go through its `logWarning()`. Only the tracker logs: SwiftLint's `no_direct_logging` rule bans `Logger` at any level, `os_log` and `NSLog` elsewhere, and detekt's `ForbiddenMethodCall` bans `Log.e`, `Log.wtf`, `Log.w`, `Log.i`, `Log.d`, `Log.v` and `Log.println`. Create a Swift `Logger` with `Logger(category:)`, whose subsystem is the bundle ID from the build settings, never a hard-coded ID. Swift tests pass `RecordingErrorTracker` (`ios/SharedTests/`). Every cleanup path gets a test with a dependency that fails. Before committing changes to `lib/` that add async calls, cleanup code, catch blocks or data-layer implementations, run the `error-handling-review` project skill and resolve its findings.
- Heart-rate readings are health data, and they stay on the phone, encrypted. [`docs/security.md`](docs/security.md) describes how, and what checks it; keep it current in the same change. Readings never leave the phone, except the current snapshot sent to the user's own watch: no networking code, analytics or third-party services that see them. That's PulseLink's scope, not a rule for every health app: a consumer one would usually back readings up to the cloud and download them again, onto a new phone or once there's room. Doing that here would be its own change to these rules, designed as section 11 of `docs/security.md` describes. The database stays encrypted (`EncryptedDatabase`), in its backup-excluded folder (`pulseLinkDatabasePath`). Keys and other secrets go only in `SecretStore` (the Keychain or Android Keystore): never in a file, the database, a log or the repository; a type that holds one prints it as `redacted`. SQL is constant text, with values in bound variables. The `avoid_sql_string_building` lint (`tool/pulselink_lints`) enforces this, in tests too; where a value truly can't be bound, such as a pragma, check it can't change the statement and ignore the lint with a comment saying why. No health data (a heart rate, RR intervals, skin contact) in a log message or an error passed to a tracker: whatever reaches one could reach a crash reporting service. No lint can tell what a value means, so reviews check this.
- Release builds never show simulated or debug data: heart rate comes only from a real strap the user picks. Code that makes fake data or debug tooling, such as the demo source and the debug override (with its demo-data toggle), goes in debug-only files: named `debug_*.dart`, or in a `debug/` folder. Only `debugApp`, which `main()` uses when not in release mode, may reach it, so release builds don't contain it, and the pre-merge release-binary check proves that. That includes the idea of demo data itself: `HeartRateSource` (strap or demo) and everything that holds or shows it, such as the demo badge, are debug-only, and release code has no demo case to switch on. It also includes writing demo data to storage: stored rows don't say where they came from, and demo marks go in tables of their own (`demo_readings`, `demo_connection_events`), which only debug-only code creates and writes to, so release databases don't have them. On the watch, preview data stays inside `#if DEBUG` (see "SwiftUI previews"). Swift code about demo data, such as the watch's demo label and its Pigeon API, goes inside `#if DEMO_DATA` ... `#endif`, a condition only the Debug and Profile configurations define, since profile builds run `debugApp` too; the pre-merge release-preview check looks for it in the release binaries.
- User-facing text goes in `lib/l10n/app_en.arb`, never in a string literal in the UI. Read it through the `AppLocalizations` class that `flutter gen-l10n` generates from the ARB file, as `context.l10n.tryAgain`, so a missing or misspelled string is a compile error, and the app can be translated later without touching the widgets. Give every string a description, for whoever translates it, and use typed placeholders (`int`, `DateTime` with a format) and plurals rather than building text by concatenation or interpolation in Dart. The `no_hardcoded_ui_strings` lint (`tool/pulselink_lints`) enforces this. Debug-only code (`debug_*.dart` files and `debug/` folders) is exempt, since release builds drop it; where a literal truly isn't text for the user, ignore the lint with a comment saying why. The watch app's text goes in its string catalog, `ios/PulseLinkWatch/Localizable.xcstrings`, the same way: read it through the symbols Xcode generates from the catalog, as `Text(.noStrapTitle)` or `.updatedAt(time: time)`, so a missing or misspelled string is a compile error here too. Give every string a comment, set it to be managed manually (`"extractionState" : "manual"`), since Xcode generates symbols only for those, and where the phone shows the same text, use the same name as in `app_en.arb`. Use named placeholders (`%(time)@`, `%(beatsPerMinute)lld`) and plural variations rather than building text in Swift. SwiftLint's `no_hardcoded_watch_text` rule flags any string literal in `ios/PulseLinkWatch/UI`, other than SF Symbol and preview names; for one that isn't text to translate, use `Text(verbatim:)` with a comment saying why. Demo-data text must do that: the catalog ships in release builds, which never mention demo data.
- A change the app's user can see (a feature, a fix they'd notice, a new requirement or limitation) adds a line under `[Unreleased]` in `CHANGELOG.md`, in the same branch, written for the user rather than about the code. Changes to tooling, tests and docs need none. The pre-merge checks look for it with `tool/release.py changelog-check`. Cut releases and hotfixes with the `cut-release-or-hotfix` skill and finish them with `finish-release-or-hotfix`; "Releases" and "Hotfixes" in `docs/git-workflow.md` describe the process. The version lives only in `pubspec.yaml`, and the build number goes up by one for every build that leaves this Mac.

## Project overview

The app, working name **PulseLink**, connects to a standard Bluetooth heart-rate chest strap, shows live heart rate on the iPhone and on an Apple Watch, and records workout sessions for later review.

Goals:

- Learn Flutter and Dart well enough to talk credibly about architecture, state management and platform channels.
- Get hands-on with the hard parts of medical-style mobile apps: BLE connection handling, reconnection, background limits and showing stale or missing data honestly.
- Learn how a Flutter iOS app works with a native SwiftUI watchOS app.
- Finish with a clean, tested, documented GitHub repo for my portfolio.

Non-goals for v1:

- A Wear OS watch app (Android runs the phone app only)
- Cloud sync, accounts or a backend. A consumer health app would usually have them, to back readings up and download them again onto a new phone or once there's room; [`docs/security.md`](docs/security.md) section 11 says what that would take.
- Medical-grade accuracy, alerts or diagnosis

Disclaimer to include in the app and README: "For learning and fitness use only. Not a medical device."

## Tech stack and architecture

Flutter can't build watchOS apps, so the watch app is native SwiftUI. It talks to the Flutter app through Apple's WatchConnectivity framework, in Swift, which Dart calls through Pigeon.

| Layer | Choice | Notes |
| --- | --- | --- |
| Phone UI | Flutter (iOS + Android) | Material 3; one codebase |
| State | Bloc (flutter\_bloc) | Cubits for simple screens; a full Bloc for the connection state machine |
| BLE | CoreBluetooth (iOS) and Android's BLE APIs, through Pigeon platform channels | Scan, connect, subscribe to notifications; written by hand for learning, with Dart, Swift and Kotlin generated from one contract in `pigeons/` |
| Storage | `drift` (SQLite), through `drift_flutter` | Every reading, kept 30 days (Milestone 9; see the storage plan under Milestones), and sessions as named time ranges over them (Milestone 11) |
| Screen | `wakelock_plus` | Keeps the screen on while a session records, until Milestone 7's background streaming (Milestone 11) |
| Charts | `fl_chart` | The History tab's chart, and later each session's |
| Navigation | `go_router`, with typed routes from `go_router_builder` | Tabs and session links need a router; the first two screens didn't (see the navigation plan under Milestones) |
| Watch app | SwiftUI, watchOS | Embedded in the iOS Runner project |
| Phone-watch bridge | WatchConnectivity in Swift, called from Dart through Pigeon (`pigeons/watch_api.dart`) | Written by hand for learning, rather than the `watch_connectivity` package |
| Text | gen-l10n (`flutter_localizations`, `intl`) | Every string in `lib/l10n/app_en.arb`, read through the generated, typed `AppLocalizations`; the watch app's in a string catalog, through the symbols Xcode generates |
| Errors and logs | `TrackerService` (Dart), `ErrorTracker` (Swift and Kotlin) | The one place each language logs, through `dart:developer`, the unified log and Logcat for now; a crash reporting service plugs in there |
| Tests | `flutter_test`, `mocktail`, bloc\_test, Swift Testing, JUnit | Fakes for BLE and watch |
| CI | GitHub Actions | Analyze, format, test and lint; app builds come in Milestone 10 |

Layers in the Flutter app, top to bottom:

1. **UI**: widgets only. They rebuild from Bloc states (BlocBuilder) and send events.
2. **Blocs and Cubits**: connection state machine, live session, history.
3. **Domain**: plain Dart models (`HeartRateSample`, `Session`, `ConnectionState`) and the HR packet parser.
4. **Data**: `StrapDataSource` interface with `BleStrapDataSource` and `FakeStrapDataSource`; `StrapScanner` interface with `BleStrapScanner`; `ReadingStore` and `SessionRepository` on drift; `WatchBridge` interface with a platform-channel implementation.

&#91;embedded content: PulseLink architecture · strap to phone to watch\]

Heart-rate packets enter only through the data layer, and watch messages leave only through it, so both can be swapped for fakes in tests.

Watch messaging, using the right WatchConnectivity API for each job:

- Live heart rate while the watch app is open: `sendMessage` (needs the watch reachable; drop samples if it isn't).
- Latest state when the watch app launches: `updateApplicationContext`, holding last bpm, timestamp and connection status.
- Watch commands such as start or stop a session: `sendMessage` from the watch, answered by the phone.

Every value shown on phone or watch carries its timestamp. The UI marks data older than 10 seconds as stale instead of showing it as current.

## Feature scope

MVP (phone):

- Scan for devices advertising the Heart Rate Service, then pick and pair one
- Live screen: big bpm number, last-updated time, connection status, sensor-contact indicator, battery level if available
- Clear states: scanning, connecting, connected, reconnecting, disconnected, Bluetooth off, permission denied
- Automatic reconnect to the last device after a drop or app restart (Milestone 7)
- Demo mode using `FakeStrapDataSource`, so the app works with no hardware (also useful for screenshots and tests); in debug and profile builds only, since release builds show only a real strap's data

MVP (watch):

- Live bpm with a stale-data indicator and connection status
- Shows a clear "phone not reachable" state

Nice-to-have (Milestone 9, Stored readings and history):

- Store every reading from a connected strap (bpm or why there's none, skin contact, RR intervals, timestamp, and whether it's a strap's or demo data) as it arrives, and keep it for 30 days
- A chart of every stored reading, with gaps shown as gaps; it's still there after the app is killed and restarted

Nice-to-have (Milestone 11, Sessions):

- Start and stop a session: a named time range over the stored readings, kept until it's deleted; the screen stays on while it records
- Session list and session detail: duration, average, min and max, and a chart, with gaps shown as gaps
- Start and stop session buttons on the watch that control the phone

Stretch, in priority order:

1. Watch complication showing the latest bpm and its age
2. iOS home-screen widget and Live Activity during a session
3. Heart-rate zones and an alert when you leave your zone
4. Export a session to CSV, and optionally write workouts to Apple Health / Health Connect
5. Heart-rate variability (RMSSD) from RR intervals
6. Watch connects to the strap directly with CoreBluetooth when the phone is away

## Milestones

Each milestone ends with something I can run on a device and a commit. Each one gets a short note in `docs/learning-log.md`.

1. **Setup and skeleton.** Install Flutter, Xcode and Android Studio. Create the project, folder structure, lint rules (`flutter_lints` or `very_good_analysis`), flutter\_bloc and an empty CI workflow.
   - Done when: the app runs on my iPhone and an Android phone, and CI is green.
2. **Domain and fake data.** Models, the HR packet parser with unit tests, the `StrapDataSource` interface, `FakeStrapDataSource` and the live screen in demo mode.
   - Done when: demo mode shows a moving bpm with timestamps, and the parser tests pass.
3. **Real BLE on iOS.** Done. On iOS: Bluetooth permission, scan filtered by service UUID, device picker (listing straps already connected to the phone), connect, subscribe to notifications, battery level, a "Strap disconnected" state with Try again, and an Open Settings button when permission is denied. Native BLE code in Swift behind a Pigeon contract. Android reports that BLE isn't supported yet, and runs in demo mode.
   - Done when: on an iPhone, a real strap shows live bpm and battery level, and every failure (Bluetooth off, permission denied, strap unreachable, strap dropped) is explained on screen.
4. **Real BLE on Android.** Done. Kotlin scanning and connecting behind the same Pigeon contract, runtime permissions (`BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT`; the app needs Android 12 or later, so no location permission), a hand-written GATT queue, retries after GATT error 133, staying under Android's scan throttling, and the battery level. The Dart above the data layer is shared with iOS and needed no changes. The `connectedDevice` foreground service for streaming in the background was built (`feat/Milestone4_ForegroundService`) and works, but moved to Milestone 7, so both platforms gain background streaming together.
   - Done when: the same checks as Milestone 3 pass on an Android phone.
5. **Apple Watch app.** Done. A native SwiftUI watchOS app embedded in the iOS app, fed over WatchConnectivity: the phone's Swift sends a snapshot of the live state, as a live message and as the application context, through a second Pigeon contract. The watch shows the bpm with when it was measured, marks it stale after 10 seconds by its own clock, shows why there's no heart rate, tags demo data, says when the iPhone has been unreachable for 5 seconds, and shows the latest state on launch. Swift Testing covers both apps, in `RunnerTests` and `PulseLinkWatchTests`. It needs only the iOS app, so it didn't depend on Milestone 4.
   - Done when: the watch shows live bpm with its age and connection status, and handles "phone not reachable".
6. **Hardening and Enhancements.** Done. Made what Milestones 1-5 built sturdier and ready to show, in place of the reliability work first planned here, which moved to Milestone 7: all user-facing text in `app_en.arb`, read through the generated `AppLocalizations`; Swift safety rules for the native code; a separate bundle ID for each build, and IPA export; release builds that show only real data, with demo data and the debug override kept to debug builds; license headers; SwiftLint in CI; the app icon; CI pinned to the project's Flutter version; error reporting through `TrackerService` and `UncaughtErrorReporter`, with native `ErrorTracker`s, placeholders for redacting personal information, and lint rules that ban logging around them; and reporting a dropped strap when iOS restarts Bluetooth.
   - Done when: the epic passes every pre-merge check, the release builds run on an iPhone (with the watch) and an Android phone, and it merges into `develop`.
7. **BLE Reliability** (nice-to-have). Connection state machine (a Bloc), automatic reconnect with backoff, Bluetooth off and on, app backgrounded, remembering the last device, and the in-app debug log; on iOS, one shared `CBCentralManager` and the `bluetooth-central` background mode; on Android, the `connectedDevice` foreground service shelved in Milestone 4. Most of it is shared Dart, so Android runs it too, but only the iPhone is checked for the rest.
   - Done when: on an iPhone, I can walk out of range and back, toggle Bluetooth, background the app, and kill and reopen it, and it always recovers or explains itself; and on an Android phone, streaming carries on in the background.
8. **Polish and portfolio** (nice-to-have). Done. Made the repo ready to walk through: the Swift reformatted to one checked style, with Bluetooth work moved onto `BleActor`, off the main thread (iOS 17 or later); portable guides to the project's conventions; a release process with `tool/release.py`, a changelog and skills, and the 1.0.0 release with a version label; demo GIFs and a watch screenshot in the README, with a 5-minute tour; the hazard table; the connect-and-stream diagram; and tests filled in, with the native Bluetooth decisions moved into pure, tested types and Swift coverage reported. The repo was already public. CI building the apps moved to Milestone 10.
   - Done when: I can walk through the repo in an interview in 5 minutes.
9. **Stored readings and history** (nice-to-have). In progress. Every reading from a connected strap is stored in drift (SQLite), encrypted, as it arrives and kept for 30 days, and a History tab charts them. The app says when readings can't be saved, or the phone is nearly full. Navigation moves to `go_router`, following the navigation plan below. See the storage plan below. Sessions, first planned here, moved to Milestone 11.
   - Done when: 20 minutes of readings save and chart correctly, with any gap shown as a gap; readings stored before the app was killed show in the chart after a restart; and readings older than 30 days are deleted.
10. **CI builds** (nice-to-have). CI builds the Android app on Ubuntu and the iOS app, with the watch app, on macOS (no code signing), and runs the Swift tests on macOS. Moved from Milestone 8. Until then, the pre-merge checks build both apps and run the Swift tests locally.
   - Done when: a push builds both apps and runs the Swift tests in CI, and a broken native build fails CI.
11. **Sessions** (nice-to-have). Split from Milestone 9, in its own epic. A session is a named time range over the stored readings, kept, with its readings, until it's deleted. Start and stop one on the phone or the watch, then see it in a session list, with a detail screen of its stats and chart. Until Milestone 7, readings only arrive while PulseLink is on screen, so a recording session keeps the screen on. See the sessions plan below.
   - Done when: a 20-minute session saves and charts correctly, with any gap shown as a gap; the watch can start and stop it; and its readings are kept past 30 days, until it's deleted.

Milestones 7-11 are nice-to-haves: plan as if the project may be shown in interviews without them, so Milestones 1-6 must stand on their own. They're built in the order 8, 9, 11, 7, 10: stored readings and sessions come before reliability, so Milestones 9 and 11 work with what Milestone 7 hasn't built yet (no background streaming, no automatic reconnect) and record the gaps that leaves.

Then pick stretch items, starting with the watch complication.

Storage plan (Milestone 9):

Every reading is stored, so nothing a strap sends is lost, and a session (Milestone 11) can be named after the fact.

- **Tables:**
  - `readings`: when it was measured (UTC), measured or unavailable (with the reason), the bpm, and skin contact. One row per sample, about one a second while connected. Not the strap's ID: it only means something to this phone's Bluetooth stack, and nothing needs to tell straps apart yet.
  - `rr_intervals`: each reading's RR intervals, in order, so heart-rate variability can be worked out later.
  - `connection_events`: when a strap connected or dropped, so the history can say why there's a gap.
  - Debug and profile builds only: `demo_readings` and `demo_connection_events`, the IDs of rows that are demo data, each deleted with its row. They aren't in the schema: `DebugDemoMarker`, a debug-only file, creates them with the first demo row and is all that writes to them, so a release build's database never has them.
- **Writing:** each reading is written as it arrives, so while writing works, a crash loses at most the one in flight. Writing belongs to the data layer: `SwitchableStrapDataSource` hands every sample from the current source to `ReadingRecorder`, after the debug override (in debug builds) has rewritten it, so what's stored is what's shown. Writing runs beside the live screen, never in its way: the screen and the watch show each sample as it arrives, from memory, so a failing database never stops the live bpm. The database is the source of truth for history; `ReadingRecorder`, holding what isn't stored yet, is the source of truth for what's live.
- **Save queue:** what can't be written waits in memory, in order, until it can be: at most 4 hours of readings (about 14,400, a few MB), dropping the oldest past that. One save runs at a time, writing up to 100 in one transaction, so a backlog clears in seconds. After a failure it tries again in 5 seconds, doubling to once a minute, and when the app leaves or comes back to the foreground; whatever asks, it never tries again within 5 seconds of a failure, and new samples don't ask while it's behind. Its status (saving, or behind since a time, with why and whether some were dropped) drives the storage banner. The queue is lost if the app is killed while it's behind: writing it to a file would break the encryption rule, and wouldn't help on a full disk.
- **Reading back:** the History tab's chart shows every stored reading. It queries the database for the time range on screen each time it opens, so what was stored before a restart is there with nothing loaded at launch. While it's open, `ReadingStore.addResults` tells it when more has been stored, and it fetches only what's new. Up to an hour is drawn from single readings; a longer range (a day is up to 86,400) uses a query giving each minute's minimum, average and maximum, worked out in SQL, with a minute split in two at any gap inside it, so gaps are as exact as with single readings. A failed query says so, with Try again, and never looks like an empty history. The live screen still starts with no reading: an old bpm is never shown as current.
- **Gaps:** a stretch of more than 10 seconds with no heart rate (the stale threshold) is a gap, even if the strap was sending without one, such as with no skin contact. Charts break the line there, with the reason from `connection_events` where there is one, and the stats leave it out, so a gap never looks like readings.
- **Retention:** readings older than 30 days are deleted at launch, then at the first reading stored a day or more after the last deletion. Stored readings drive it rather than a timer: the store only grows as they're stored. It's in the data layer, following the store's own results, not what the app shows. Milestone 11 exempts readings in a session.
- **Full disk:** when a reading doesn't fit, the store deletes the oldest hour of readings and tries again. Deleting needs journal space too, so 1 MB of it is set aside once the first reading is stored. It deletes one batch at most until a reading is stored again, so a full phone can't cost the whole history. If there's still no room, the store says storage is full.
- **Demo data:** demo readings are stored too, marked as demo, so history can be tried without a strap; the history tags them as the live screen does. Release builds never produce any, and each build has its own bundle ID, so its own database.
- **Privacy:** readings stay on the device and are never sent anywhere; cloud backup and restore is out of scope (see `docs/security.md` section 11). The database is encrypted with SQLite3MultipleCiphers, under a random key kept in the iOS Keychain or Android Keystore, this device only, and is left out of backups and transfers to a new phone. See [`docs/security.md`](docs/security.md).
- **Errors:** the data layer returns typed results (`ReadingStoreResult` and the like), as for Bluetooth. Untrusted input applies here too: a row read back that doesn't make a valid domain value (such as a bpm outside 1 to 250) is skipped and reported, never shown.
- **Tests:** drift runs in memory in unit tests, so the schema, writes, gaps, retention and every failure path are tested without a device. A schema version and migration tests from the first release of the schema on.

Feature branches, in order, each merged into `epic/Milestone9_StorageAndHistory`:

1. `feat/Milestone9_Database`: the `ReadingStore` contract, what it stores and returns, and retention, with no database yet.
2. `feat/Milestone9_DriftComponents`: drift and the database schema, used by nothing yet.
3. `feat/Milestone9_DriftReadingStore`: `ReadingStore`'s drift implementation, opened at launch, and demo marks in debug builds, in tables only they create.
4. `feat/Milestone9_SecurityLints`: the `avoid_sql_string_building` lint, and bloc state changes logged by type only, so no heart rate reaches a tracker.
5. `feat/Milestone9_SecretStore`: `SecretStore`, for keys and other secrets, in the Keychain or Android Keystore.
6. `feat/Milestone9_DatabaseKey`: `DatabaseKeys`, which finds or makes the database's random 256-bit key in `SecretStore`, starting fresh only when the key is truly gone.
7. `feat/Milestone9_EncryptedDatabase`: the database encrypted with SQLite3MultipleCiphers under that key, kept out of backups, and `docs/security.md`.
8. `feat/Milestone9_Recording`: storing every reading and connection event, from `SwitchableStrapDataSource`.
9. `feat/Milestone9_SaveBuffer`: the save queue: what can't be stored waits in memory, and storing is tried again, one save at a time and never within 5 seconds of a failure.
10. `feat/Milestone9_RecorderStates`: no change the user sees: `ReadingRecorder`'s queue becomes `UnsavedQueue`, and its saving and retrying a sealed set of states, so it can't stop trying. A store that throws is tried again like one that fails.
11. `feat/Milestone9_SaveLimit`: no change the user sees: `ReadingRecorder`'s status says how close the readings waiting are to the most it keeps (far off, near or reached), in place of whether any were dropped.
12. `feat/Milestone9_SaveWarning`: a dismissible banner that doesn't block the app, saying when readings aren't being saved (storage full, or another failure) or some were dropped, with Retry now. A dismissed warning comes back when it gets worse, clears and returns, or goes on (after an hour, and as the queue nears its limit).
13. `feat/Milestone9_DiskSpaceOverride`: debug builds' Disk space override button fakes a full disk (None and Full), without deleting real readings.
14. `feat/Milestone9_LowStorage`: the banner also warns when the phone is nearly full, under 500 MB free, clearing above 750 MB, from a platform call (iOS's `volumeAvailableCapacityForImportantUsage`, Android's `StatFs`), checked at launch, on returning to the foreground, as soon as a save finds storage full, and otherwise at most every 15 minutes as readings are saved; and the Disk space override button gains Close to full.
15. `feat/Milestone9_WatchStorage`: the watch keeps showing the heart rate, with a small "Not saving" line while the phone can't save readings.
16. `feat/Milestone9_Router`: no change the user sees: today's two screens move behind `go_router`, with typed routes.
17. `feat/Milestone9_Navigation`: Live and History tabs, each keeping its own back stack, with a placeholder in History until the chart.
18. `feat/Milestone9_ChartData`: no change the user sees: the per-minute query for long ranges, and splitting the heart rate at its gaps, with each gap's reason.
19. `feat/Milestone9_ChartCubit`: no change the user sees: `ReadingsChartCubit`, which reads an hour, a day or a week at a time, and adds what's new as it's stored.
20. `feat/Milestone9_ReadingsChart`: the History tab's chart of every stored reading, drawn with `fl_chart`.
21. `feat/Milestone9_DemoHistory`: debug and profile builds only: the Demo badge in the History tab while its chart includes demo readings.
22. `docs/Milestone9_Wrapup`: the hazard table's rows for stored readings (gaps that look like readings, recording failing silently, readings shown but not saved, the save queue lost on a crash, storage full), the learning log, the test plan and the README.

Sessions plan (Milestone 11):

- **Table:** `sessions`: a name, when it started and when it ended (none while recording). A session's readings are those measured in that range. It's a new schema version, with a migration and its test.
- **Retention:** readings a session covers are kept past 30 days, until the session is deleted.
- **Screens:** `/sessions/:id` for the session detail, in the History branch, following the navigation plan below.

Feature branches, in order, each merged into `epic/Milestone11_Sessions`, which starts from `develop` once Milestone 9 has merged into it:

1. `feat/Milestone11_Sessions`: starting and stopping a session, the recording indicator, and keeping the screen on.
2. `feat/Milestone11_SessionHistory`: the session list, and session detail with its stats and the same chart over the session's range.
3. `feat/Milestone11_WatchControls`: the watch's start and stop buttons, a new message `kind` answered by the phone, and the watch start/stop diagram in `docs/architecture.md`.
4. `docs/Milestone11_Wrapup`: the hazard table's session rows (a session lost on a crash, the wrong session started or stopped from the watch), the learning log, the test plan and the README.

Navigation plan (Milestones 9 and 11):

Before it, `MaterialApp(home:)` and one `Navigator.push` of the strap picker, which returned the picked `DiscoveredStrap`, were enough, and already type-safe. Milestone 9 adds a Live and History tab bar, and Milestone 11 a session detail screen that's worth linking to, which is where `go_router` pays off.

- Typed routes only: `go_router_builder`'s `@TypedGoRoute` classes, pushed as `const StrapPickerRoute().push<DiscoveredStrap>(context)`. No path strings in app code, and no `state.extra`, which is an `Object?` that would need an unchecked cast.
- A link is outside input, like a BLE packet: declare path parameters as `String` and parse them with a value type's `tryParse` (such as `SessionId.tryParse`), which returns `null` for a bad value. A bad session ID is treated like an unknown path, below; it never throws.
- Route tree: a `StatefulShellRoute` with Live (`/`) and History (`/sessions`) branches, so each tab keeps its own back stack; `/sessions/:id` for the session detail (Milestone 11); the strap picker pushed from the Live branch over the tab bar, still returning a `DiscoveredStrap` (inside the branch, it would go on scanning while History shows).
- `composition.dart` creates the `GoRouter` through `pulseLinkRouter` (`lib/app/router.dart`), with cubits and scanners captured in the route builders. `PulseLinkApp` uses `MaterialApp.router`. Screens keep constructor injection and never read the router themselves; what they open is passed in as callbacks. The generated route classes (`lib/app/routes.dart`) give typed locations and pushes only: they'd have to look a screen's dependencies up through `BuildContext`, where a missing one fails at runtime. The router takes each path from its route class, and a test opens every route by its generated location, so the two can't come apart.
- Debug-only routes and demo sessions live in `debug_*.dart` files, added only from `debugApp`, so the release-binary check still proves release builds leave them out.
- A link to an unknown path only opens the app, with no not-found page: `onException` leaves what's showing as it is, or opens the live screen if the link launched the app. It's an expected outcome: at most a `logInfo()`, never a reported error.
- Tests: each route built with a fake ID; an unknown path or malformed ID opening the live screen at launch, and changing nothing while the app is open; the picker still returning a strap through the router; switching tabs keeping each tab's back stack.
- Order: first move today's two screens behind the router with no change in behavior, on its own branch; then add the History tab on top.

## BLE details

Most chest straps use the standard Bluetooth Heart Rate Service, so one parser works for every brand.

| Item | UUID | Use |
| --- | --- | --- |
| Heart Rate Service | `0x180D` | Filter scans by this |
| Heart Rate Measurement | `0x2A37` | Notify: live bpm, contact, RR intervals |
| Body Sensor Location | `0x2A38` | Read once (optional) |
| Battery Service / Battery Level | `0x180F` / `0x2A19` | Read, or notify if supported |

Heart Rate Measurement packet: byte 0 is a flags byte; the fields after it are little-endian.

- Bit 0: bpm format. 0 = one byte (uint8), 1 = two bytes (uint16).
- Bits 1-2: sensor contact. Bit 2 = feature supported, bit 1 = contact detected.
- Bit 3: energy expended present (uint16, kJ). Skip it if present.
- Bit 4: RR intervals present. Each one is a uint16 in units of 1/1024 second, and there can be several per packet.

Parser test fixtures to start with:

- `[0x16, 0x48, 0x00, 0x04]` → 72 bpm, contact detected, RR = \[1000 ms\]
- `[0x01, 0xB4, 0x00]` → 180 bpm (16-bit format), contact not supported
- Malformed or short packets → a parse error, never a crash or a wrong number

Platform setup:

- **iOS**: `NSBluetoothAlwaysUsageDescription` in Info.plist; the `bluetooth-central` background mode so notifications keep arriving while backgrounded. Background scans must filter by service UUID. BLE doesn't work in the iOS Simulator, so use a real iPhone.
- **Android 12+** (the app's minimum, `minSdk = 31`): `BLUETOOTH_SCAN` (with `neverForLocation`) and `BLUETOOTH_CONNECT`, asked for in Kotlin when a scan starts. Older versions would also need location permission, and location services switched on, to scan. To keep streaming in the background, use a foreground service of type `connectedDevice` (Android 14 also needs the matching foreground-service permission).

Reliability rules to build in (Milestone 7):

- One connection state machine owns all transitions; the UI only renders its state.
- Reconnect with backoff (1, 2, 4, 8 seconds, then every 30 seconds), and stop when the user disconnects on purpose.
- Android: GATT error 133 is common, so retry after a short delay; don't start scans more than about 5 times in 30 seconds, or Android silently throttles them.
- Treat "no packet for 10 seconds" as stale, even if the link still says connected.
- Log every state change with a timestamp to an in-app debug screen. It makes BLE bugs much easier to diagnose.

Hardware: any strap that supports Bluetooth (not only ANT+), about $30-$100, such as a Polar H10, Wahoo TICKR or Coospo H6. Without one, a spare Android phone running nRF Connect can act as a fake heart-rate sensor (GATT server), alongside the app's own demo mode.

## Testing, CI and docs

Testing:

- Unit tests: packet parser (fixtures above), connection state machine Bloc (every transition, using bloc\_test), session stats.
- Widget tests: live screen in each connection state, including stale data.
- Fakes: `FakeStrapDataSource` with scripted drops and reconnects; `FakeWatchBridge`.
- Native: Swift Testing in `RunnerTests` (iPhone app, including the shared message encoding and decoding) and `PulseLinkWatchTests` (watch app), and JUnit for the Kotlin; `tool/test_swift.sh` runs the Swift tests on simulators and prints each app's coverage. Each decision in the native Bluetooth code is a pure type with its own tests, leaving only thin glue to the frameworks, which the manual checklist covers.
- Manual test checklist in `docs/test-plan.md`: out of range, Bluetooth toggled, app killed, phone locked, watch unreachable, strap battery low.

CI (GitHub Actions): `flutter analyze`, `dart format --set-exit-if-changed`, `flutter test` with coverage on every push; an Android build on Ubuntu and an iOS build on macOS (no code signing). As of Milestone 6 it runs analyze, format, the tests in a random order, the lint plugin's own checks and the native lints, with the Flutter version pinned in `pubspec.yaml`; the builds, and the Swift tests on macOS, come in Milestone 10.

Docs to commit:

- `README.md`: what it does, screenshots, demo GIF, how to run, demo mode, disclaimer.
- `docs/architecture.md`: layers, the phone-watch design, and Mermaid sequence diagrams for connect-and-stream and watch start/stop. Started in Milestone 5 with the phone app, the watch app and the messages between them; connect-and-stream added in Milestone 8; watch start/stop comes with sessions in Milestone 11.
- `docs/hazards.md`: a lightweight hazard table (hazard, cause, mitigation, remaining risk), such as stale bpm shown as current, or a session lost on crash. It mirrors how regulated teams think without claiming compliance. Added in Milestone 8, with each mitigation pointing to its code and test; stored readings add their rows in Milestone 9, and sessions in Milestone 11.
- `docs/learning-log.md`: what I learned per milestone, with Flutter-vs-native notes. Useful interview material.
- `docs/swift-vs-dart-safety.md`: where Swift's compiler is safer than Dart's, and how PulseLink makes up for each. Added in Milestone 6.
- `docs/apple-developer-setup.md`: the App IDs, capabilities and provisioning profiles the Apple Developer account needs, generated from the Xcode project by `tool/apple_developer_setup.py`, which the pre-merge checks rerun.
- `docs/google-play-setup.md`: what Google Play Console needs before the Android app can be published (package name, signing, permission declarations, Data safety), generated from the Android project by `tool/google_play_setup.py`, which the pre-merge checks rerun.

## Setup checklist and open questions

- [ ] Mac with current Xcode, plus watchOS simulator runtimes
- [ ] Flutter SDK (stable) and Android Studio; `flutter doctor` all green
- [ ] Physical iPhone and paired Apple Watch (BLE needs a real phone)
- [ ] Android phone for Android testing
- [ ] Apple Developer account. Free provisioning works on my own devices but expires every 7 days; the paid program is needed for TestFlight
- [ ] Bluetooth heart-rate strap, or a spare Android phone with nRF Connect
- [ ] Public GitHub repo with an MIT license

Open questions:

- Which features need a full Bloc (events) versus a simpler Cubit? Plan: Bloc for connection and sessions, Cubits elsewhere.
- Hand-written platform channels, or the `watch_connectivity` package? Decided in Milestone 5: hand-written Swift, called through Pigeon.
- App name and bundle ID? Decided in Milestone 6: PulseLink, `com.jpeckner.pulselink`, with `.debug` and `.profile` for those builds, so all three install side by side.
- Android-only Wear OS app later, or never?
