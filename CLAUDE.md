# PulseLink

Before working on this project, read and follow the "Instructions for Claude"
section of
[`BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md`](<BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md>).
It's the source of truth for how to work here. The rules below are repeated
from it because they apply to every change; keep the two in sync.

## No assertions

Avoid assertions as much as possible. Instead, build compile-time safe
components that can't fail at runtime:

- Make invalid states unrepresentable: sealed classes, dedicated enums and
  value types (such as `BeatsPerMinute`).
- Untrusted input (BLE packets, platform-channel messages, stored data) returns
  a typed result or `null` rather than failing.
- Switch on closed types without a catch-all. Model a fixed set of cases as an
  enum or sealed class (not an `int`, a `String` or a plain abstract class),
  and when switching on it, list every case: no `default`, `_`, untyped
  variable or other catch-all. Then adding a case is a compile error at every
  switch that must handle it, as in Swift. The `no_catch_all_cases` lint
  (`tool/pulselink_lints`) enforces this; where a catch-all is truly needed,
  ignore the lint with a comment saying why. For the same reason, don't test a
  closed type for one case with `if (x case ...)`, `is` or `==`: those
  silently skip new cases, so use a switch, with an explicit do-nothing case
  where one applies. The `use_switch_on_closed_types` lint enforces this; a
  null check such as `if (x case final y?)` is still fine.

This covers anything in app code that fails at runtime because of a programmer
error: `assert`, freezed `@Assert`, the `!` null-assertion operator, unchecked
`as` casts, `late` fields that could be read before they're set, and functions
or constructors that throw on invalid arguments (`ArgumentError`, `StateError`
and the like). That includes SDK calls that throw on an empty collection or
bad input, where Swift returns an optional: use `firstOrNull`, `tryParse` and
the like instead of `.first` or `int.parse`. Test code is exempt: `expect`,
`fail` and casts in tests are fine. The `no_assertions` lint
(`tool/pulselink_lints`) enforces this outside tests.

In the rare case where there's no alternative to an assertion, stop before
writing it. Explain the case, the alternatives considered and why each doesn't
work, and wait for explicit sign-off before proceeding any further. Once
approved, leave a short comment at that line explaining why it's needed, and
ignore the lint there.

Native code (Swift in `ios/`, Kotlin in `android/`) follows the same rule.
`tool/lint_native.sh` enforces it with SwiftLint (`.swiftlint.yml`) and
detekt (`android/config/detekt.yml`) on app code, and
`tool/check_native_lints.sh` proves each rule reports. The Runner and
PulseLinkWatch targets' SwiftLint build phases also run the Swift half on
every Xcode build, so findings show inline as errors, and every Android
build (Android Studio's Run, `flutter run`, `flutter build apk`) runs the
Kotlin half, so findings fail the build. Where a catch-all is truly needed,
disable the rule on that line with a comment saying why.

- Swift: no `!` force unwraps, `as!` casts, implicitly unwrapped optionals
  (`Type!`) or `try!`, and no `fatalError`, `precondition` or `assert`. Use
  `if let`, `guard let`, `as?` and `try?` or `do`/`catch`. Switch on the
  app's own enums without `default`. The `@unknown default` Swift requires
  for Apple's enums is fine, with a comment saying what it does and why.
- Kotlin: no `!!`, unchecked `as` casts or `lateinit`, and no `error()`,
  `require` or `check`. Use `?.`, `?:`, `as?` and `firstOrNull()`. Write
  `when` on sealed classes and enums without `else`.

Pigeon's generated `*.pigeon.swift` and `*.pigeon.kt` files are exempt.

## Swift protocol conformances

Declare a protocol conformance in its own extension whenever it adds
anything (methods, properties, initializers or subscripts), such as
`extension CentralScan: CBCentralManagerDelegate { ... }`. Then each
protocol's members sit together, apart from the type's own. A conformance
that adds nothing, such as `Equatable` synthesized for an enum, can stay
on the type's declaration. No lint checks this, so reviews do.

## Swift formatting

Indent Swift with 4 spaces, as the Xcode project and `.editorconfig` set.
A function, method or initializer with two or more parameters lists each
on its own line, with `(` ending the first line and `)` starting the line
after the last parameter:

```swift
func valueReceived(
    id: UUID,
    characteristicId: String,
    value: Data?
) {
```

One parameter can stay on the declaration's line.

Every parameter of our own functions, methods, initializers and subscripts
has an argument label, never `_`, so each call names its arguments:
`finish(outcome: .connected)`, `ScanAction(state: central.state)`. Where a
framework protocol sets the labels, such as a CoreBluetooth or
WatchConnectivity delegate method, keep its `_` and disable
`no_unnamed_parameters` around that conformance, with a comment naming the
protocol:

```swift
// CBPeripheralDelegate sets these methods' parameter labels, including
// `_`.
// swiftlint:disable no_unnamed_parameters
extension StrapConnection: CBPeripheralDelegate {
    ...
}

// swiftlint:enable no_unnamed_parameters
```

The first condition of an `if` or `guard` starts on the keyword's line.
One with two or more comma-separated conditions puts each later one on
its own line, with `{` (for `if`) or `else` (for `guard`) starting the
line after the last:

```swift
guard let sink,
    let central
else {
    return
}
```

A single condition can share the line with its `{` or `else`, and `&&`
inside a condition doesn't make it two.

Leave an empty line after a `}` that ends its line, unless the next line
closes or continues something: another `}` (such as the end of the
method), `)`, `]`, a `.modifier` chain, a `,`, or `#else`, `#elseif` or
`#endif`:

```swift
guard let sink else {
    return
}

switch action {
case .scan:
    for strap in connected {
        sink.success(strap)
    }

case .wait:
    break
}
```

A `switch` case with two or more values puts each on its own line,
aligned with the first. A case's body starts on the line below its `case`
or `default`, never after the colon (`case .a: return 1`). Every `case` and
`default` but the first has an empty line above it (above its comment, if
it has one):

```swift
switch state {
case .poweredOn:
    self = .scan

case .unknown,
     .resetting:
    self = .wait

@unknown default:
    // Swift requires this for an enum Apple may add cases to.
    self = .wait
}
```

SwiftLint's `multiline_parameters`, `multiline_parameters_brackets`,
`switch_case_on_newline`, `vertical_whitespace_between_cases`,
`blank_line_after_closing_brace` and `no_unnamed_parameters` rules check
app code, and so does
`tool/check_swift_layout.py`, for what SwiftLint can't: conditions, case
values and the 4-space indent (its own `indentation_width`, since
SwiftLint's can't allow aligned case values). Tests and `tool/` follow the
same style unchecked. Pigeon's generated Swift is exempt.

## SwiftUI previews

Preview code must never ship in a release build. Put every `#Preview`,
`PreviewProvider` and `PreviewModifier`, and the sample data and helpers
only previews use, inside `#if DEBUG` ... `#endif`, usually one block at the
end of the file. Only the Debug build configuration defines `DEBUG`, in the
Runner and PulseLinkWatch targets alike. `tool/check_swift_previews.py`
(run by `tool/lint_native.sh` and every Xcode build) reports a preview
outside `#if DEBUG`, and the pre-merge checks look for preview code in the
release binaries. Nothing marks a helper as preview-only, so reviews check
those.

## Calling Flutter from native code

Flutter only accepts calls from the platform's main thread: the main thread
on iOS, and the main (UI) thread on Android. That covers platform-channel
messages, Pigeon event sinks and Flutter API calls. Native code must never
send to Dart from any other thread.

- Swift: Bluetooth work runs off the main thread, on `BleActor`, a global
  actor whose executor is the serial queue `BleActor.queue`. `CentralScan`
  and `StrapConnection` are `@BleActor`, and CoreBluetooth managers are
  created with `queue: BleActor.queue`, so their delegate methods run
  there. A delegate method copies what it needs into `Sendable` values and
  runs the rest with `BleActor.runOnQueue(reportingTo:)`. That runs it
  right away on the queue; if a framework ever calls from elsewhere, it
  reports that and moves the work to the queue synchronously, so events
  keep their order. Calls from the main thread reach the actor with
  `BleActor.dispatch` (in order) or `await`.
- Swift: send to Dart only through `DartEvents`, which keeps the Pigeon
  sink on the main thread and hops there, in order, at the last moment.
  Build each Pigeon event inside its `send` closure, from `Sendable`
  values, since Pigeon's types aren't `Sendable`. Other types that hold
  Flutter channel state or need the main thread (UIKit, SwiftUI) are
  `@MainActor`. Where Flutter or a system framework calls them without
  actor isolation, use `runOnMainThread(reportingTo:)`. It runs the work
  right away on the main thread, or else reports that and moves it there
  with `DispatchQueue.main.async` (a `sync` hop to the main thread can
  deadlock).
- Kotlin: system callbacks such as `BluetoothGattCallback` and
  `ScanCallback` arrive on background threads. Post to the main looper, for
  example with `Handler(Looper.getMainLooper())`, before calling a Pigeon
  sink or channel.

No lint can tell which thread code runs on, so reviews check this.

## Error handling

Handle errors on purpose. Dart has no checked exceptions and no lint can tell
what throws, so this rule and the tests are the check.

- Expected failures (Bluetooth off, permission denied, strap out of range, a
  failed write) are outcomes, not exceptions. Data-layer implementations catch
  what packages and platform channels throw and return a typed result, so
  callers must handle every case. The `no_ignored_results` lint flags a typed
  result that's thrown away; to discard one on purpose, write
  `final _ = ...;` with a comment saying why.
- Cleanup in `close()`, `dispose()` and the like goes in `try`/`finally` so it
  always finishes, and the error still reaches the caller.
- Catch specific types (`on SomeException`) and never swallow an error
  silently. When an exception is left uncaught on purpose, add a short comment
  saying why and what handles it. Anything nothing catches reaches
  `UncaughtErrorReporter` (`lib/app/uncaught_error_reporter.dart`), which
  `main()` installs first and which reports it as fatal; it's a last resort
  for bugs, not a way to handle expected failures.
- Report errors through `TrackerService` (`lib/data/tracker_service.dart`),
  never `developer.log` or `print` directly, so a crash reporting service
  plugs in at one place. A caught error that shouldn't happen, such as a
  platform channel failing, is non-fatal; only `UncaughtErrorReporter`
  reports fatal ones. Expected failures and normal events (a malformed
  packet, the strap disconnecting) aren't errors: note those with its
  `logInfo()`, if at all.
- There's one `TrackerService`, which `main()` creates. A class that reports
  errors takes it as a required constructor argument, with no default, so a
  missing one is a compile error and nothing makes a second one. Tests pass
  `RecordingTrackerService` (`test/helpers/`) and check what was reported.
- Native code follows the same rule with its own `ErrorTracker`: Swift's in
  `ios/Shared/ErrorTracker.swift` (`OSLogTracker`), Kotlin's in
  `ErrorTracker.kt` (`LogcatTracker`). `AppDelegate`, `PulseLinkWatchApp`
  and `MainActivity` each create one and pass it as a required initializer
  or constructor argument. It works on any thread, unlike calls to Dart.
  Normal events go through the tracker's `logInfo()` too, and on Android
  expected failures go through its `logWarning()`. Only the tracker logs:
  SwiftLint's `no_direct_logging` rule bans `Logger` at any level, `os_log`
  and `NSLog` elsewhere, and detekt's `ForbiddenMethodCall` bans `Log.e`,
  `Log.wtf`, `Log.w`, `Log.i`, `Log.d`, `Log.v` and `Log.println`.
  Create a Swift `Logger` with `Logger(category:)`, whose subsystem is the
  bundle ID from the build settings, never a hard-coded ID.
  Swift tests pass `RecordingErrorTracker` (`ios/SharedTests/`).
- Every cleanup path gets a test with a dependency that fails.

Before committing changes to `lib/` that add async calls, cleanup code, catch
blocks or data-layer implementations, run the `error-handling-review` project
skill (`.claude/skills/error-handling-review/`) and resolve its findings.

## Security

Heart-rate readings are health data, and they stay on the phone, encrypted.
[`docs/security.md`](docs/security.md) describes how, and what checks it;
keep it current in the same change.

- Readings never leave the phone, except the current snapshot sent to the
  user's own watch. No networking code, analytics or third-party services
  that see them. That's PulseLink's scope, not a rule for every health app:
  a consumer one would usually back readings up to the cloud and download
  them again, onto a new phone or once there's room. Doing that here would
  be its own change to these rules, designed as section 11 of
  `docs/security.md` describes.
- The database stays encrypted (`EncryptedDatabase`), in its
  backup-excluded folder (`pulseLinkDatabasePath`).
- Keys and other secrets go only in `SecretStore` (the Keychain or Android
  Keystore): never in a file, the database, a log or the repository. A type
  that holds one prints it as `redacted`.
- SQL is constant text, with values in bound variables. The
  `avoid_sql_string_building` lint (`tool/pulselink_lints`) enforces this, in
  tests too. Where a value truly can't be bound, such as a pragma, check it
  can't change the statement and ignore the lint with a comment saying why.
- No health data (a heart rate, RR intervals, skin contact) in a log
  message or an error passed to a tracker: whatever reaches one could
  reach a crash reporting service. No lint can tell what a value means, so
  reviews check this.

## Release builds show real data only

Release builds never show simulated or debug data: heart rate comes only from
a real strap the user picks. Code that makes fake data or debug tooling, such
as the demo source and the debug override (with its demo-data toggle), goes in
debug-only files: named `debug_*.dart`, or in a `debug/` folder. Only
`debugApp`, which `main()` uses when not in release mode, may reach it, so
release builds don't contain it, and the pre-merge release-binary check
proves that. That includes the idea of demo data itself: `HeartRateSource`
(strap or demo) and everything that holds or shows it, such as the demo
badge, are debug-only, and release code has no demo case to switch on. It
also includes writing demo data to storage: stored rows don't say where
they came from, and demo marks go in tables of their own
(`demo_readings`, `demo_connection_events`), which only debug-only code
creates and writes to, so release databases don't have them. On the watch,
preview data stays inside `#if DEBUG` (see "SwiftUI previews"). Swift code
about demo data, such as the watch's demo label and its Pigeon API, goes
inside `#if DEMO_DATA` ... `#endif`, a condition only the Debug and Profile
configurations define, since profile builds run `debugApp` too; the
pre-merge release-preview check looks for it in the release binaries.

## User-facing text

User-facing text goes in `lib/l10n/app_en.arb`, never in a string literal in
the UI. Read it through the `AppLocalizations` class that `flutter gen-l10n`
generates from the ARB file, as `context.l10n.tryAgain`, so a missing or
misspelled string is a compile error, and the app can be translated later
without touching the widgets.

- Give every string a description, for whoever translates it.
- Use typed placeholders (`int`, `DateTime` with a format) and plurals rather
  than building text by concatenation or interpolation in Dart.
- The `no_hardcoded_ui_strings` lint (`tool/pulselink_lints`) enforces this.
  Debug-only code (`debug_*.dart` files and `debug/` folders) is exempt,
  since release builds drop it. Where a literal truly isn't text for the
  user, ignore the lint with a comment saying why.

The watch app's text goes in its string catalog,
`ios/PulseLinkWatch/Localizable.xcstrings`, the same way. Read it through the
symbols Xcode generates from the catalog, as `Text(.noStrapTitle)` or
`.updatedAt(time: time)`, so a missing or misspelled string is a compile
error here too.

- Give every string a comment, for whoever translates it, and set it to be
  managed manually (`"extractionState" : "manual"`): Xcode generates symbols
  only for those. Where the phone shows the same text, use the same name as
  in `app_en.arb`.
- Use named placeholders (`%(time)@`, `%(beatsPerMinute)lld`) and plural
  variations rather than building text in Swift.
- SwiftLint's `no_hardcoded_watch_text` rule flags any string literal in
  `ios/PulseLinkWatch/UI`, other than SF Symbol and preview names. For one
  that isn't text to translate, use `Text(verbatim:)` with a comment saying
  why. Demo-data text must do that: the catalog ships in release builds,
  which never mention demo data.

## Changelog and releases

A change the app's user can see (a feature, a fix they'd notice, a new
requirement or limitation) adds a line under `[Unreleased]` in
`CHANGELOG.md`, in the same branch, written for the user rather than about
the code. Changes to tooling, tests and docs need none. The pre-merge checks
look for it with `tool/release.py changelog-check`.

Cut releases and hotfixes with the `cut-release-or-hotfix` skill and finish
them with `finish-release-or-hotfix`; "Releases" and "Hotfixes" in
`docs/git-workflow.md` describe the process. The version lives only in
`pubspec.yaml`, and the build number goes up by one for every build that
leaves this Mac.
