# Changelog

PulseLink's releases, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html): the version name in
`pubspec.yaml` is the one users see, and the build number after the `+` goes
up by one for every build that leaves this Mac.

Every branch that changes what the app's user sees adds a line under
[Unreleased], and cutting a release moves them into its own section. See
"Releases" in [docs/git-workflow.md](docs/git-workflow.md).

> **For learning and fitness use only. Not a medical device.**

## [Unreleased]

## [2.0.0] - 2027-01-01

PulseLink now keeps your heart rate and charts it: Milestone 9 of the
[build plan](<BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md>).
Build number 3.

### Added

- **A History tab with a chart of your heart rate.** PulseLink keeps your
  readings for 30 days, and shows them an hour, a day or a week at a time.
  Touch the chart to see the numbers. Times with no heart rate are left
  blank, and listed below with the reason, if PulseLink knows it.
- **A warning when readings can't be saved.** Your heart rate keeps
  showing if your phone runs out of space, or saving fails for another
  reason, and PulseLink keeps the readings until it can save them, trying
  again on its own. A banner says so, with Retry now; if you dismiss it, it
  comes back if things get worse or an hour later. PulseLink keeps up to
  about 4 hours of readings waiting, and says if it had to let the earliest
  go.
- **"Not saving on iPhone" on the watch.** While the phone can't save
  readings, the watch says so under the heart rate, which keeps showing.
- **A warning when your phone is nearly full.** Under 500 MB free, a
  banner suggests freeing space before readings stop being saved.

### Security

- **Readings are encrypted on your phone,** with a key that never leaves
  it, and are left out of phone backups and transfers to a new phone. A
  new phone starts with no readings.

### Requirements

- iPhone with iOS 17.0 or later; Apple Watch with watchOS 10.0 or later.
- Android phone with Android 12 (API 31) or later.
- A Bluetooth chest strap that implements the standard Heart Rate Service.

### Known limitations

The first three are planned for later milestones, which are nice-to-haves.

- **No automatic reconnect.** After the strap drops, tap Try again. Coming
  in Milestone 7 (BLE Reliability).
- **No streaming in the background.** Heart rate updates, and is saved, only
  while the app is open, so History has a gap for any other time. Milestone 7
  adds iOS's background Bluetooth mode and an Android foreground service.
- **No sessions.** Recording and reviewing named workouts come in
  Milestone 11.
- **iPhone builds are Ad Hoc only,** so they install only on devices
  registered in the distribution profiles. See "iOS Ad Hoc builds" in the
  [README](README.md).
- **The Android release APK is signed with the debug key,** so it's for
  sideloading only: it can't go on Google Play, and an APK built on another
  computer can't update it.

## [1.0.0] - 2026-12-08

The first release: Milestones 1-6 of the
[build plan](<BLE Heart-Rate Monitor Flutter + Apple Watch Build Plan.md>).
Build number 2; earlier Ad Hoc builds were 0.1.0 (1).

### Added

- **Strap picker.** Scans for chest straps advertising the standard Heart
  Rate Service, and lists straps already connected to the phone.
- **Live screen.** Heart rate in bpm with the time of the last reading, and
  skin contact and the strap's battery level, when the strap reports them.
  When readings stop arriving, it says so and shows when the last one came.
- **Every failure explained on screen:** Bluetooth off or unavailable,
  Bluetooth permission denied (with a button that opens Settings), strap not
  reachable, a device that isn't a heart-rate strap, and strap disconnected
  (with Try again).
- **iPhone:** native CoreBluetooth code in Swift, behind a Pigeon contract.
- **Android:** native Bluetooth code in Kotlin behind the same contract, with
  a GATT request queue, retries after GATT error 133 and scans kept under
  Android's throttling limit. The Dart above it is shared with iOS.
- **Apple Watch app.** Shows the phone's heart rate with how old it is, marks
  it stale after 10 seconds, says why there's no heart rate, says when the
  iPhone has been out of reach for 5 seconds, and shows the latest state as
  soon as it opens.
- **Real data only.** Release builds show heart rate only from a real strap.
  Demo mode and the debug override are in debug and profile builds only.
- **Side-by-side builds.** Debug, profile and release builds each have their
  own bundle ID, name and icon, on iPhone, Apple Watch and Android.
- **The app's version and build number,** under the disclaimer at the bottom
  of the main screen.
- **The app icon:** a red heart with a white ECG trace.

### Requirements

- iPhone with iOS 17.0 or later; Apple Watch with watchOS 10.0 or later.
- Android phone with Android 12 (API 31) or later.
- A Bluetooth chest strap that implements the standard Heart Rate Service.

### Known limitations

These are planned for later milestones, which are nice-to-haves.

- **No automatic reconnect.** After the strap drops, tap Try again. Coming
  in Milestone 7 (BLE Reliability).
- **No streaming in the background.** Heart rate updates only while the app
  is open. Milestone 7 adds iOS's background Bluetooth mode and an Android
  foreground service.
- **No sessions or history.** Recording and reviewing workouts come in
  Milestone 9.
- **iPhone builds are Ad Hoc only,** so they install only on devices
  registered in the distribution profiles. See "iOS Ad Hoc builds" in the
  [README](README.md).
- **The Android release APK is signed with the debug key,** so it's for
  sideloading only: it can't go on Google Play, and an APK built on another
  computer can't update it.

[Unreleased]: https://github.com/jpeckner/PulseLink/compare/v2.0.0...HEAD
[2.0.0]: https://github.com/jpeckner/PulseLink/compare/v1.0.0...v2.0.0
[1.0.0]: https://github.com/jpeckner/PulseLink/releases/tag/v1.0.0
