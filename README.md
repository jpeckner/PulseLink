# PulseLink

A Flutter app that connects to a standard Bluetooth heart-rate chest strap, shows
live heart rate on an iPhone (or Android phone) and on an Apple Watch, and
charts the last 30 days of it. Readings are kept encrypted on the phone, and
never leave it except for the current one, sent to your own watch. Recording
named workout sessions is planned.

> **For learning and fitness use only. Not a medical device.**

<p align="center">
  <img src="docs/images/demo-ios.gif" alt="PulseLink running on an iPhone" width="280">
  &nbsp;&nbsp;
  <img src="docs/images/demo-android.gif" alt="PulseLink running on an Android phone" width="280">
</p>
<p align="center"><em>iPhone (left) and Android (right). History shown with simulated readings.</em></p>
<p align="center">
  <img src="docs/images/watch.png" alt="PulseLink on an Apple Watch, showing 80 bpm and when it was updated" width="220">
</p>
<p align="center"><em>Apple Watch, showing the iPhone's reading</em></p>

## A 5-minute tour

Where to look, in order, to see how the app works and how it's kept safe.
Each stop takes under a minute.

1. **The shape of it.** [Architecture](docs/architecture.md), sections 1
   and 5: the four Dart layers, then one strap from picking it to a bpm on
   screen, through the native code and back. Everything is built once, in
   [`lib/app/composition.dart`](lib/app/composition.dart), and passed in
   through constructors, so any part can be swapped for a fake in tests.
2. **Readings you can trust.** The strap's raw bytes are parsed in one
   place, which never throws:
   [`heart_rate_measurement_parser.dart`](lib/domain/heart_rate_measurement_parser.dart),
   with its [tests](test/domain/heart_rate_measurement_parser_test.dart). A
   bpm exists only from 1 to 250
   ([`BeatsPerMinute`](lib/domain/beats_per_minute.dart)), and
   [`LiveHeartRateCubit`](lib/blocs/live_heart_rate/live_heart_rate_cubit.dart)
   marks a reading out of date 10 seconds after it was measured. The
   [hazard table](docs/hazards.md) lists what could mislead the user, and
   the code and test that prevent each.
3. **Native Bluetooth, on the right threads.** On iOS,
   [`StrapConnection`](ios/Runner/BLE/StrapConnection.swift) connects on a
   global actor, [`BleActor`](ios/Runner/BLE/BleActor.swift), and sends to
   Dart only through [`DartEvents`](ios/Runner/Components/DartEvents.swift),
   which hops to the main thread in order. On Android,
   [`LeConnection`](android/app/src/main/kotlin/com/jpeckner/pulselink/ble/LeConnection.kt)
   runs one GATT operation at a time through
   [`GattQueue`](android/app/src/main/kotlin/com/jpeckner/pulselink/ble/GattQueue.kt).
   The [Pigeon contracts](pigeons/) type every message between Dart and
   native code.
4. **The watch judges for itself.** The phone sends snapshots over
   WatchConnectivity ([architecture](docs/architecture.md), section 4), and
   the watch works out what to show, staleness included, by its own clock,
   in one pure, tested type:
   [`WatchHeartRateDisplay`](ios/PulseLinkWatch/UI/WatchHeartRateDisplay.swift).
   [`HeartRateSnapshot`](ios/Shared/HeartRateSnapshot.swift) decodes each
   message completely or rejects it.
5. **Every reading kept, and kept private.**
   [`ReadingRecorder`](lib/data/reading_recorder.dart) stores each reading
   without ever holding up the live screen, and queues and retries what
   can't be saved ([diagram](docs/architecture.md#saving-and-trying-again)).
   The database is [encrypted](docs/security.md) under a key in the Keychain
   or Android Keystore. In the History tab,
   [`HeartRateHistory`](lib/domain/heart_rate_history.dart) splits the chart
   at each gap, so missing time never looks like readings.
6. **Guardrails that run on every change.** The project's own lints
   ([`tool/pulselink_lints`](tool/pulselink_lints), SwiftLint and detekt)
   ban assertions, catch-all switches and ignored results in all three
   languages, so whole kinds of crashes, bugs, and unhandled cases can't
   be written.
   [`tool/pre_merge.py`](tool/pre_merge.py) runs every check before a
   merge, including building the release apps and proving no demo or debug
   code is in them ([synopsis](docs/pre-merge-checks-synopsis.md)).
7. **How it was built.** The
   [build plan](<BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md>)
   splits the work into milestones, the
   [learning log](docs/learning-log.md) records what each taught and what a
   regulated team would add, and the [changelog](CHANGELOG.md) and
   [git workflow](docs/git-workflow.md) show how releases are cut.

## Status

Version 1.0.0 covers Milestones 1-6, plus Milestone 8's version label; see
the [changelog](CHANGELOG.md) for what it does, what it needs and its known
limitations. Milestone 8 is done too, and Milestone 9's stored readings and
history are built, ahead of the next release. Milestones 11, 7 and 10 are
still to come, in that order, built one at a time. See the
[build plan](<BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md>), the
[learning log](docs/learning-log.md), the
[architecture](docs/architecture.md) diagrams, the
[hazard table](docs/hazards.md), the [security](docs/security.md)
practices, and the [manual test plan](docs/test-plan.md) for checks that
need a real phone, strap or watch.

- [x] 1. Setup and skeleton
- [x] 2. Domain and fake data (demo mode)
- [x] 3. Real BLE on iOS
- [x] 4. Real BLE on Android
- [x] 5. Apple Watch app
- [x] 6. Hardening and Enhancements
- [ ] 7. BLE Reliability (nice-to-have)
- [x] 8. Polish and portfolio (nice-to-have)
- [ ] 9. Stored readings and history (nice-to-have)
- [ ] 10. CI builds (nice-to-have)
- [ ] 11. Sessions (nice-to-have)

## Tech stack

Flutter (iOS + Android), Material 3 via `material_ui`, `flutter_bloc` for state,
`go_router` for navigation, `drift` for the encrypted SQLite database,
`fl_chart` for the chart, `freezed` for immutable models and states,
gen-l10n for text, `very_good_analysis` for lints. iOS native dependencies
use Swift Package Manager only; no CocoaPods. The watchOS
app is native SwiftUI. The phone talks to it over WatchConnectivity, in Swift,
which Dart calls through Pigeon.

```
lib/
  app/      app root, routes, theme, Bloc observer
  ui/       widgets only; render state and send events
  blocs/    Blocs and Cubits
  domain/   plain Dart models and the heart-rate packet parser
  data/     BLE, storage and watch bridge, behind interfaces
```

## Running

Requires Flutter 3.50.0 (stable). `pubspec.yaml` pins it
(`environment.flutter`): `flutter pub get` fails on any other version, and CI
installs that one. To upgrade Flutter, change it there.

```bash
flutter pub get
flutter run
```

The app starts with **no strap**: tap **Find strap** to pick one. On an
iPhone, that needs a physical phone, since BLE doesn't work in the iOS
Simulator. Every build starts on real data. Debug and profile builds can
switch to demo data from the debug override (see "Debug tools"), where
`FakeStrapDataSource` simulates a strap and the screen shows a "Demo" badge.
Release builds only ever show heart rate from a real strap: demo data and the
other debug tooling live in debug-only code, which they don't contain.
On Android (12 or later, with Bluetooth LE), **Find strap** works the same
way; the first scan asks for the Nearby devices permission, and the emulator
can't reach a real strap. On both platforms, streaming stops soon after the
app goes to the background; keeping it going comes in Milestone 7.

The iOS project includes an Apple Watch app, so Flutter needs a device ID to
run on an iOS simulator: `flutter run -d <id>`, with an ID from
`flutter devices`. The watch app comes with the iPhone app: the iPhone installs
it on its paired watch, which can take a minute. To run it straight away, or on
a watch simulator paired with the iPhone simulator, run the `PulseLinkWatch`
scheme from Xcode. It shows what the phone app shows, including demo data.

Debug, profile and release builds install side by side, on iOS, Android and
the watch, so a release build can stay on the phone while you develop. Each
has its own ID, name and icon background:

| Build | iPhone and Android ID | Watch app ID | Name | Icon background |
| --- | --- | --- | --- | --- |
| Debug | `com.jpeckner.pulselink.debug` | `com.jpeckner.pulselink.debug.watchkitapp` | PulseLink Debug | Grey, `#8E8E93` |
| Profile | `com.jpeckner.pulselink.profile` | `com.jpeckner.pulselink.profile.watchkitapp` | PulseLink Profile | Green, `#248A3D` |
| Release | `com.jpeckner.pulselink` | `com.jpeckner.pulselink.watchkitapp` | PulseLink | White |

- **iOS:** `PULSELINK_BUNDLE_ID`, `PULSELINK_DISPLAY_NAME` and
  `PULSELINK_APP_ICON` (`AppIcon`, `AppIcon-Profile` or `AppIcon-Debug`), set
  once per configuration at the project level in `Runner.xcodeproj`. Every target
  builds its own from them. Apple requires the watch app's ID to start with
  the iPhone app's, and its companion ID matches the iPhone app's, so each
  watch app talks only to the phone app of the same build. Xcode's automatic
  signing registers each ID with your team the first time you build that
  configuration for a device.
- **Android:** `applicationIdSuffix`, and `appName` and `appIcon` manifest
  placeholders, per build type in `android/app/build.gradle.kts`. Debug and
  Profile use an adaptive icon, `ic_launcher_build`, whose background colour
  is in `android/app/src/debug/res` and `android/app/src/profile/res`. The
  app isn't on Google Play yet;
  [docs/google-play-setup.md](docs/google-play-setup.md) lists what Play
  Console will need, generated from the project.

The icon is a red heart with a white ECG trace. Release has more than one
version of it:

- **iPhone:** an Icon Composer document, `ios/Runner/AppIcon.icon`, so iOS 26
  can show it in Dark, Clear and Tinted as well as Default. Xcode makes the
  icons for older iOS versions from it. Debug and Profile use plain asset
  catalog icons, so they look the same in every appearance.
- **Android:** an adaptive icon with a monochrome layer, which launchers tint
  for themed icons. Debug and Profile have none.
- **Watch:** one icon per build.

`tool/make_build_icons.swift` draws the design and writes every icon, so
change the design or a colour there, then regenerate them:

```bash
swift tool/make_build_icons.swift
```

To build the Profile or Release app as an IPA, see "iOS Ad Hoc builds" below.

Models and states use `freezed`, which generates `*.freezed.dart` files. They're
committed, and CI fails if they're out of date. After changing an annotated
class:

```bash
dart run build_runner build --delete-conflicting-outputs
```

To clean every build output and cache and regenerate everything (packages,
freezed code and, on macOS, the iOS project config), for example when builds
act strangely or after switching branches or upgrading Flutter:

```bash
tool/regenerate.sh
```

Checks (the same ones CI runs):

```bash
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

The Swift tests run on simulators: `ios/RunnerTests` on an iPhone and
`ios/PulseLinkWatchTests` on an Apple Watch (macOS only; CI doesn't run them
until Milestone 10). The script prints each app's line coverage, and its
files below 100%:

```bash
tool/test_swift.sh
```

Lints come from `very_good_analysis`, plus
`always_put_control_body_on_new_line`. Together with
`curly_braces_in_flow_control_structures`, that means every `if`, `else`,
`for`, `while` and `do` body has braces, even a one-line `if (x) return;`.
A few more built-in lints bring it closer to Swift's compile-time checks:
`unsafe_variance`, `close_sinks`, `unreachable_from_main`,
`avoid_implementing_value_types` and `prefer_void_to_null`.
`analysis_options.yaml` says why each is on, and
[docs/swift-vs-dart-safety.md](docs/swift-vs-dart-safety.md) lists each place
Swift is safer than Dart and how the project makes up for it.

`flutter analyze` also runs the project's own lint rules from
`tool/pulselink_lints`, an analyzer plugin enabled in `analysis_options.yaml`
(VS Code shows them too):

- `keep_pigeon_imports_local`: a Pigeon-generated `*.pigeon.dart` file is
  imported only from its own folder (and subfolders), and never exported.
  Pigeon can't make a field private, so its raw types stay in the data layer,
  which converts them into domain types. Tests are exempt.
- `no_assertions`: no `!`, unchecked `as`, `late` without an initializer,
  `assert`, thrown `Error`, or SDK calls that throw where Swift returns an
  optional (`.first`, `int.parse`; use `firstOrNull`, `tryParse`), outside
  tests.
- `no_catch_all_cases`: no `default`, `_` or other catch-all when switching on
  an enum, `bool` or sealed type.
- `no_dynamic`: no written `dynamic`, including in type arguments such as
  `Map<String, dynamic>`; use `Object?` or a precise type.
- `no_hardcoded_ui_strings`: no string literal as a `Text`'s text or a
  user-facing argument such as `tooltip:`, `semanticLabel:`, `label:` or
  `title:`; it goes in `lib/l10n/app_en.arb` (see "Text and translations").
  Tests and debug-only code are exempt.
- `no_ignored_results`: no thrown-away value of an enum or sealed type, such
  as a typed result. Discard one on purpose with `final _ = ...;`.
- `no_nested_collection_for`: no `if` or `for` directly inside a `for` in a
  list, set or map literal, where Dart has no braces for it. Use `where` or
  `expand`. One on its own, such as `if (isStale) ...[`, is fine.
- `use_switch_on_closed_types`: no `if (x case ...)`, `is` or `==` test that
  picks out some cases of an enum, `bool` or sealed type and skips the rest;
  use a switch. Null checks are fine.

After changing the plugin, restart the Dart analysis server (in VS Code:
"Dart: Restart Analysis Server"). The plugin is its own package with its own
checks; run `dart pub get` in its folder first (`tool/regenerate.sh` does it):

```bash
cd tool/pulselink_lints && dart format lib test && dart analyze && dart test
```

If the plugin fails to load, `flutter analyze` still reports no issues, so a
clean analyze doesn't prove the rules ran. `tool/check_lint_plugin.sh` does:
it analyzes a file that breaks each enabled rule and fails unless every one
reports. CI runs it after analyzing.

Locally, the analysis server runs a cached, compiled copy of the plugin
(under `~/.dartServer/.plugin_manager`). After switching branches, that copy
can be built from another branch's plugin and silently lack newer rules. The
script spots this and rebuilds it by touching the plugin's files. If an
editor shows a rule missing, touch `tool/pulselink_lints/lib/main.dart` and
restart the analysis server.

## iOS Ad Hoc builds

The Profile and Release builds can be exported as Ad Hoc IPAs, signed for the
devices registered in their distribution profiles. Release uses Ad Hoc for now;
App Store profiles will replace these later.

Profile:

```bash
flutter build ipa --profile --export-options-plist=ios/ExportOptions-Profile.plist
```

Release:

```bash
flutter build ipa --release --export-options-plist=ios/ExportOptions-Release.plist
```

Each writes `build/ios/ipa/pulselink.ipa`, so the second build replaces the
first; copy or rename the IPA before building the other.

| Build | Export options | iPhone app profile | Watch app profile |
| --- | --- | --- | --- |
| Profile | `ios/ExportOptions-Profile.plist` | PulseLink - Profile | PulseLink Watch App - Profile |
| Release | `ios/ExportOptions-Release.plist` | PulseLink | PulseLink Watch App |

The Apple Developer account needs an App ID and a distribution profile for
each app; [docs/apple-developer-setup.md](docs/apple-developer-setup.md)
lists them, generated from the project.

Before building, this Mac needs:

- the "iPhone Distribution: Justin Peckner (ER3Y6PM2YR)" certificate, with
  its private key, in the keychain;
- the profiles above, downloaded (for example from Xcode's Settings >
  Accounts > Download Manual Profiles). A profile's name is as shown in the
  Apple Developer account; if one changes, update the export options file.

Every device must be registered in the matching profile: the iPhone in the
iPhone app's profile, and the paired Apple Watch in the watch app's.

`flutter build ipa` exits 0 even when the export fails, so check the end of
its output for "Built IPA"; an error there, such as a missing certificate or
profile, means no IPA was made.

To install, install the IPA on the iPhone, then install the watch app from the
iPhone's Watch app (My Watch > Available Apps). The watch can't install the IPA
directly: it reports that the app isn't made for it.

## Text and translations

Every string the phone app shows comes from `lib/l10n/app_en.arb`, through Flutter's
gen-l10n (`flutter_localizations` and `intl`, configured in `l10n.yaml`). It
generates `AppLocalizations`, with one typed getter or method per string, so
the UI reads `context.l10n.tryAgain`, and a missing or misspelled string is a
compile error. The app is English only for now.

To add a string:

1. Add it to `app_en.arb` with an `@` entry: a description, plus typed
   placeholders if it has any (`int`, or `DateTime` with a format such as
   `jms`). Use an ICU plural rather than choosing words in Dart.
2. Run `flutter gen-l10n` (`flutter run` and `flutter build` also do it), and
   commit the regenerated `lib/l10n/app_localizations*.dart`. CI fails if
   they're out of date.
3. Use it as `context.l10n.yourString`. Tests find text through
   `test/helpers/english.dart`.

The `no_hardcoded_ui_strings` lint flags a string literal in the UI. Debug-only
code (`debug_*.dart` files and `debug/` folders) is exempt, since release
builds drop it. To add a language later, add `app_<code>.arb` beside the
English one and regenerate; `MaterialApp` picks it up through
`AppLocalizations.supportedLocales`. The watch app has its own
strings, below.

The watch app's strings are in a string catalog,
`ios/PulseLinkWatch/Localizable.xcstrings`, which Xcode turns into symbols, so
the UI reads `Text(.noStrapTitle)`, and a missing string is a compile error
there too. To add one, open the catalog in Xcode, add a key with its English
text and a comment, and set it to be managed manually, which is what makes
Xcode generate its symbol. Use named placeholders, such as `%(time)@`. Xcode's
editor also adds languages. SwiftLint's `no_hardcoded_watch_text` rule flags a
string literal in the watch app's UI.

## iOS build warnings

Every iOS build shows six Swift concurrency warnings, such as "sending 'api'
risks causing data races" or "var 'bleApiPigeonMethodCodec' is not
concurrency-safe". They're expected, and they're all in Pigeon's generated
`ios/Runner/Pigeon/*.pigeon.swift` files; the hand-written Swift has none.

- **Why they appear:** the Runner target turns on complete concurrency
  checking (`SWIFT_STRICT_CONCURRENCY = complete`), so the hand-written BLE
  code is checked for data races as strictly as Swift 6 checks it. That
  checking covers every file in the target, including generated ones.
- **What Pigeon 30.0.2 generates:**
  - a mutable global codec (`bleApiPigeonMethodCodec`);
  - `@async` host API handlers that pass the non-`Sendable` `api` and
    `reply` into a `Task`;
  - a reference to Flutter's `FlutterEndOfEventStream` global, which Flutter
    doesn't mark as concurrency-safe.

  Flutter calls all of these on the main thread, so none of them races in
  practice.
- **Why they aren't fixed or hidden:** `tool/pigeon.sh` regenerates those
  files, so hand edits would be lost, and Swift can't silence warnings for one
  file. Turning complete checking off would hide real problems in the
  hand-written code.
- **Why the app is still in Swift 5 mode:** Swift 6 mode turns these warnings
  into errors, so the app wouldn't build. Once Pigeon generates
  concurrency-safe Swift, switch the target to Swift 6.

Xcode's build log also has "Metadata extraction skipped, no
AppIntents.framework dependency found". Xcode prints that for any app that
doesn't use App Intents, and it's harmless.

## Debug tools

Debug and profile builds (never release builds) include a debug override,
for switching to demo data and exercising the app's warning states, with demo
data or a real strap:

1. Long-press the **PulseLink** title. Four buttons appear above the
   disclaimer. They start out matching what's on screen, so revealing them
   doesn't change anything, though the heart rate moves up if they need the
   room.
2. **Data source: Real strap / Demo** switches between real data and demo data.
   The app always starts on real data. Switching to demo data drops any strap;
   switching back shows "No strap connected", and **Find strap** picks one.
3. **Skin-contact detection: supported / not supported** switches between a
   strap that can detect skin contact and one that can't.
4. **Data override: …** cycles through the conditions that kind of strap can
   be in:
   - Supported: **None → No data (stale) → No skin contact → Zero bpm →
     Implausible bpm**
   - Not supported: **None → No data (stale) → Zero bpm → Implausible bpm**
     (such a strap can't report no skin contact; switching to it from No skin
     contact resets to None)

   No data (stale) drops samples, so "No data from strap" appears after the
   real 10-second threshold.
5. **Disk space override: None → Close to full → Full** fakes the disk.
   Close to full reports 100 MB free: readings still save, and the banner
   warns the phone is nearly full. Full fakes a full disk: readings keep
   showing, but none are saved, and the banner says so. Back to **None**,
   the free space is checked again, and the readings waiting in memory are
   saved at once, or 5 seconds after the last try, as when you come back to
   the app after freeing space. It fakes the disk above the real database,
   so no real readings are deleted to make room.
6. Long-press the title again to hide the buttons and turn the reading and
   disk space overrides off. Demo data, if on, stays on until switched
   back.

Release builds don't contain this code: only `debugApp`
(`lib/app/debug/debug_app.dart`) creates it, `main()` uses `debugApp` only in
its non-release branch, and because `kReleaseMode` is a compile-time
constant, the release compiler removes that branch.

## Logs and error reporting

Each language logs in one place, so a crash reporting service plugs in
there and nowhere else. Each of these classes has its Crashlytics calls in
comments, and passes messages through placeholders for removing personal
information, which remove nothing yet.

| Code | Class | Where it goes for now | How to read it |
| --- | --- | --- | --- |
| Dart | `TrackerService` (`lib/data/tracker_service.dart`) | `dart:developer`, named `ble`, `bloc`, `watch`, `settings`, `storage`, `readings` or `uncaught` | DevTools' Logging view, while `flutter run` is attached |
| Swift (iPhone and watch) | `OSLogTracker` (`ios/Shared/ErrorTracker.swift`) | Apple's unified log, under the build's bundle ID, such as `com.jpeckner.pulselink.debug` | Console.app on a Mac, with the device selected, filtered on that subsystem |
| Kotlin | `LogcatTracker` (`ErrorTracker.kt`) | Logcat, tagged `LeScan`, `LeConnection`, `AppSettingsOpener` or `FreeSpaceReader` | Android Studio's Logcat, or `adb logcat` |

`main()`, `AppDelegate`, `PulseLinkWatchApp` and `MainActivity` each create
their app's only tracker and pass it to everything that logs, as a required
argument. Errors that shouldn't happen go to `logError`, and normal events
to `logInfo` (and, on Android, expected failures to `logWarning`). Errors
nothing catches reach `UncaughtErrorReporter`, which reports them as fatal.
SwiftLint and detekt fail the build on any logging outside the trackers; see
"Error handling" in [CLAUDE.md](CLAUDE.md).

## Commit messages

Commits follow the template in [`.gitmessage`](.gitmessage): a
conventional-commit subject, a why-focused body, and traceability trailers
(`Refs`, `Requirements`, `Risk-Controls`, `Safety-Impact`, `SOUP-Changes`,
`Verification`), modeled on how regulated teams trace changes. Git doesn't read
config from the repo, so enable it once per clone:

```bash
git config commit.template .gitmessage
```

## License

[MIT](LICENSE)
