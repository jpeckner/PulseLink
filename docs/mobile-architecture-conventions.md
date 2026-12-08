# Mobile architecture conventions

A portable set of architecture conventions for a mobile app with a
cross-platform UI (such as Flutter) over native code (Swift on iOS and
watchOS, Kotlin on Android): layering and injection, error handling,
threading across the language boundary, release builds, file organization,
build configurations, toolchain pinning and testing. Most of it applies to
fully native apps too. Give this file to Claude in another mobile project
and ask it to apply it.

Related guides: `swift-style-and-lint-rules.md`,
`kotlin-style-and-lint-rules.md`, `dart-flutter-style-and-lint-rules.md`
and `pre-merge-checks-synopsis.md`.

## Instructions for Claude

When asked to apply this guide to a project:

1. Read it all, then compare it with the project's current structure and
   list the gaps before changing anything. These conventions shape the
   whole app, so agree on the order with the user.
2. Add the conventions the project adopts to its own instructions
   (`CLAUDE.md` or equivalent), so they apply to every later change.
3. Make the changes in small branches, one convention at a time, each
   building and passing tests.

## Layering and dependency injection

- **Layers, top to bottom:** UI (widgets or views only, no logic), state
  (Blocs, Cubits, view models), domain (plain models and parsers), data
  (interfaces with platform and fake implementations).
- **Hardware and platform behind interfaces:** a `StrapDataSource`
  interface with `BleStrapDataSource` and `FakeStrapDataSource`, a
  `WatchBridge` with a platform-channel implementation. Untrusted data
  enters only through the data layer and is converted to domain types
  there, so everything above can be tested with fakes.
- **One composition root:** `main()` (and, natively, `AppDelegate`, the
  watch app's `App` and `MainActivity`) creates every long-lived object and
  passes it down **through constructors**. No service locators, no
  singletons, no global state. A missing dependency is then a compile
  error, not a runtime lookup failure.
- **Swap points documented:** the architecture doc lists each interface
  and what can replace it.

## Error handling

Handle errors on purpose. Dart has no checked exceptions and no lint can
tell what throws, so these rules and the tests are the check.

- **Expected failures are outcomes, not exceptions:** Bluetooth off,
  permission denied, device out of range, a failed write. Data-layer
  implementations catch what packages and platform channels throw, as
  specific types, and return a typed (sealed) result, so callers must
  handle every case.
- **Cleanup always finishes:** `close()`, `dispose()`, `stop()` and the
  like do their work in `try`/`finally`, so the error still reaches the
  caller but nothing is leaked. Steps that can't throw (cancelling a
  timer) come before ones that can.
- **Never swallow an error silently.** Catch specific types; when an
  exception is left uncaught on purpose, a comment says why and what
  handles it.
- **One tracker per language,** created at the composition root and
  passed as a **required constructor argument with no default**, so a
  missing one is a compile error and nothing makes a second one:
  - Dart: `TrackerService`; Swift: an `ErrorTracker` protocol with an
    `OSLogTracker`; Kotlin: an `ErrorTracker` interface with a
    `LogcatTracker`.
  - **Levels:** `logError` for an error that shouldn't happen (a bug, or a
    system failure the app gets past), `logWarning` for an expected failure
    worth noting (Android), and `logInfo` for normal events (the device
    disconnecting).
  - **Only the tracker logs:** lint rules ban `print`, `developer.log`,
    `Logger`, `os_log`, `NSLog` and `android.util.Log` elsewhere. A crash
    reporting service then plugs in at one place.
  - **Redaction:** the tracker redacts messages and errors before they
    leave it (placeholders, ready for personal data), so no report carries
    raw identifiers.
  - Swift loggers use the bundle ID from the build settings as their
    subsystem, never a hard-coded one, so each build configuration's logs
    stay separate.
  - It works on any thread.
- **A last-resort reporter:** installed first in `main()`, it routes the
  framework's uncaught-error hooks (Flutter's `FlutterError.onError` and
  `PlatformDispatcher.instance.onError`) to the tracker as fatal, while
  keeping the framework's own presentation. It's for bugs, not expected
  failures. A state-management observer (`BlocObserver`) reports state
  errors the same way.
- **Tests check what was reported:** tests pass a recording tracker
  (`RecordingTrackerService`, `RecordingErrorTracker`) and assert on its
  entries. Every cleanup path has a test with a dependency that fails.
- **A review skill:** before committing changes that add async calls,
  cleanup code, catch blocks or data-layer code, run an error-handling
  review that checks each item above against the diff.

## Threading across the native boundary

A cross-platform framework accepts calls only from the platform's main
thread: the main thread on iOS, the main (UI) thread on Android. That
covers platform-channel messages, event sinks and framework API calls.
Native code never sends to the framework from another thread.

- **Swift:**
  - Types that hold framework channel state, or need the main thread
    (UIKit, SwiftUI), are `@MainActor`.
  - Heavy or device work (Bluetooth) runs off the main thread on its own
    global actor, whose executor is a serial queue; system managers such as
    `CBCentralManager` are created on that queue, so their delegate methods
    run there in order.
  - Where a framework calls in without actor isolation (delegate methods,
    framework callbacks), check the thread before using
    `assumeIsolated`: if it's the expected one, run the work right away; if
    not, **report it to the tracker and move the work** to the right thread
    or queue, instead of letting `assumeIsolated` stop the app. Never hop
    to the main thread with a synchronous dispatch, which can deadlock.
  - Send to the framework through one type that holds the event sink on
    the main thread and hops there, in order, at the last moment, building
    each event from `Sendable` values (generated channel types usually
    aren't `Sendable`).
  - Where Swift can't see that a non-`Sendable` value stays on one thread,
    and a runtime check guarantees it, `nonisolated(unsafe)` with a comment
    saying why is the narrow escape hatch.
- **Kotlin:** system callbacks (`BluetoothGattCallback`, `ScanCallback`)
  arrive on background threads. Post to the main looper
  (`Handler(Looper.getMainLooper())`) before calling an event sink or
  channel.
- No lint can tell which thread code runs on, so reviews check this.

## Platform channels

- **One contract, generated code for every language:** define each
  channel once (for Flutter, a Pigeon file in `pigeons/`) and generate the
  Dart, Swift and Kotlin sides. Hand-written code implements the generated
  interfaces.
- **Generated types stay at the boundary:** they usually have public,
  mutable fields, so only the data-layer folder that holds them uses them,
  converting them to domain types (a lint can enforce this).
- **Generated code in its own folder or package** on each platform
  (`ios/Runner/Pigeon/`, `…/pigeon/` in Kotlin), excluded from lints and
  formatting, and regenerated by one script.
- **Platform errors are outcomes too:** a `PlatformException` for a
  missing native handler becomes a typed "unsupported" result, while other
  channel failures are reported as errors.

## Release builds show real data only

Release builds never show simulated or debug data.

- Fake data sources and debug tooling live in debug-only code (in Dart,
  `debug_*.dart` files or `debug/` folders), reached only from the debug
  branch of `main()`, so the release compiler drops them.
- SwiftUI previews, and the sample data only they use, sit inside
  `#if DEBUG`.
- Pre-merge checks search the release binaries to prove neither shipped.

## File organization

- **Group by feature,** not by kind: `BLE/`, `Watch/`, `Components/`,
  `Pigeon/` on iOS; `ble`, `components`, `pigeon` packages on Android; a
  watch app's `UI/` and `Components/`. The app's entry point stays at the
  top.
- **Folders match groups and packages:** Xcode groups are backed by real
  folders, and Kotlin packages match their directories.
- **Shared code only if every target uses it:** code shared by the phone
  and watch apps goes in `Shared/`; code one app uses stays in that app's
  target, with its tests.
- **Tests mirror the code:** same package or folder as what they test.
- **One protocol conformance per extension** in Swift (see the Swift
  guide), so each protocol's members sit together.

## Build configurations side by side

Debug, Profile and Release each get their own app identity, so all three
install on one device at once and are easy to tell apart:

| Build | Bundle / application ID | Name | Icon |
| --- | --- | --- | --- |
| Debug | `com.example.app.debug` | App Debug | Grey background |
| Profile | `com.example.app.profile` | App Profile | Green background |
| Release | `com.example.app` | App | Normal |

- **iOS:** define per-configuration build settings (`APP_BUNDLE_ID`,
  `APP_DISPLAY_NAME`, `APP_ICON`) and use them in
  `PRODUCT_BUNDLE_IDENTIFIER`, `INFOPLIST_KEY_CFBundleDisplayName` and
  `ASSETCATALOG_COMPILER_APPICON_NAME`. Companion targets derive their IDs
  (`$(APP_BUNDLE_ID).watchkitapp`), so they always match the phone app.
- **Android:** `applicationIdSuffix` and `manifestPlaceholders` (app name
  and icon) per build type, with each build type's icon in its own
  `src/<buildType>/res`.
- **Icons generated, not hand-drawn per build:** a small script draws each
  variant from one design, so they stay consistent.
- **Test builds for others:** keep `ExportOptions-<Config>.plist` files
  for Ad Hoc IPA export, and document the steps in the README.

## Toolchain pinning

- **One framework version,** pinned exactly where both developers and CI
  read it (for Flutter, the `flutter:` constraint in `pubspec.yaml`, which
  CI installs with `flutter-version-file`), so they can't drift.
- **Lint rule sets pinned** to a version (`very_good_analysis`'s versioned
  options file), so lint changes are deliberate upgrades.
- **Native linters pinned too:** download SwiftLint at a fixed version and
  verify its SHA-256 before use; pin detekt's plugin version.
- **CI runners pinned** (`ubuntu-24.04`, not `ubuntu-latest`), since
  tools can depend on system libraries.
- **Swift Package Manager only** on iOS, no CocoaPods, with a CI check that
  no `Podfile` appears.
- **Package versions checked, not remembered:** look up current versions
  on the registry before adding or upgrading a package.

## Testing

- **Shuffle test order** on every run, with the seed recorded, so order
  dependence is caught early.
- **Fakes over mocks:** recording fakes for collaborators whose calls
  matter (trackers, bridges), failing fakes for cleanup paths, stubs for
  platform services, in a shared `test/helpers/` folder.
- **Native unit tests** for native logic: Swift Testing for the phone and
  watch apps, JUnit for Kotlin. Keep native logic in pure types (an action
  enum computed from a state, a parser) so it's testable without the
  device.
- **Guards against empty runs:** every test runner and linter fails if it
  ran nothing, and a probe plants a violation of every lint rule to prove
  each one reports.
- **A manual test plan** for what automated tests can't reach (hardware,
  OS permission dialogs, companion devices), with a dated run log of each
  real-device check.
