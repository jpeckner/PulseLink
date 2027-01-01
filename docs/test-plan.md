# Manual test plan

Checks that need a real phone and strap: BLE doesn't work in the iOS
Simulator or the Android emulator, and these cover what unit and widget tests
can't. Run them on a debug build (`flutter run` on a connected iPhone or
Android phone) before merging an epic into `develop`, and note each run in
the log at the end. The Apple Watch checks need an iPhone and its paired
watch, but no strap: demo data (from the debug override, in a debug build)
drives them.

Each milestone adds its own section. Milestone 7 will add walking out of
range and back, toggling Bluetooth while connected, backgrounding the app
(on both platforms, once Android's background streaming lands), and killing
and reopening it.

## Setup

- An iPhone, or an Android phone with Android 12 or later, with Bluetooth
  on, and PulseLink's Bluetooth permission not yet decided (delete and
  reinstall the app to reset it).
- A heart-rate strap that supports Bluetooth (not only ANT+). Dampen its
  electrodes and wear it. Without one, a second phone running nRF Connect
  can act as a heart-rate sensor.
- Nothing else connected to the strap: no other phone, watch or gym machine.

## Milestone 3: Real BLE on iOS

### Launch and demo data

- [ ] **Launch:** the app opens on real data: "No strap connected", with a
  **Find strap** button.
- [x] **Demo data:** long-press the title, then tap **Data source: Real strap**,
  the first of four buttons. The screen shows a "Demo" badge, a moving bpm,
  the update time, and an 80% battery in the app bar, and the button reads
  **Data source: Demo**. Tap it again: back to "No strap connected".

### Finding a strap

- [ ] **First scan asks for permission:** tap **Find strap**. iOS asks for
  Bluetooth permission (with the `Info.plist` text). Allow it. The picker
  says it's looking for heart-rate straps.
- [ ] **Strap listed:** the strap appears by name within a few seconds.
- [ ] **Tips:** with the strap off or far away, tips about dampening the
  strap and disconnecting other devices appear after about 15 seconds.
- [ ] **Already connected:** connect the strap to another app on the phone
  (such as the strap maker's app), then open the picker. The strap is listed
  with a green check, and the progress bar is hidden.
- [ ] **Bluetooth off while scanning:** turn Bluetooth off in Control Center
  with the picker open. It says "Bluetooth is off". Turn it back on, and
  scanning resumes by itself.
- [ ] **Closing stops the scan:** close the picker. No strap is connected,
  and the live screen still shows what it did before: "No strap connected",
  or demo data.

### Connecting and live data

- [ ] **Connect:** pick the strap. The Demo badge goes, if demo data was on
  (debug and profile builds),
  and a live bpm
  arrives within a few seconds, close to the strap maker's app.
- [ ] **Skin contact:** take the strap off. The screen says there's no skin
  contact (or shows "--" for a strap that can't detect contact). Put it back
  on, and the bpm returns.
- [ ] **Battery:** the app bar shows the strap's battery level, matching the
  strap maker's app. A strap without the Battery Service shows no battery
  and still connects.

### Failures

- [ ] **Strap disconnected:** while connected, take the strap's battery out
  or walk far away. "Strap disconnected" appears straight away, not after 10
  seconds. Put the battery back, tap **Try again**, and it reconnects.
- [ ] **Can't reach the strap:** pick a strap, then turn it off before it
  connects. After about 10 seconds, the screen says "Can't reach the strap".
- [ ] **Not a heart-rate strap:** using nRF Connect, advertise the Heart Rate
  Service with no Heart Rate Measurement characteristic, then pick it. The
  screen says "Not a heart-rate strap".
- [ ] **Bluetooth off:** turn Bluetooth off, then tap **Try again** or open
  the picker. Both say "Bluetooth is off", with no Open Settings button.
- [ ] **Permission denied:** in Settings > PulseLink, turn Bluetooth off.
  Reopen PulseLink (iOS restarts it), then open the picker. It says
  "Bluetooth permission needed", with an **Open Settings** button.
- [ ] **Open Settings:** tap **Open Settings**. Settings opens on PulseLink's
  page. Allow Bluetooth and go back. PulseLink restarts and can scan.

### Debug override

- [ ] **On a real strap:** while connected, long-press the title and step
  through **Data override: …**. Each condition shows its warning, and **None**
  shows the strap's own reading again.
- [x] **Disk space override:** tap **Disk space override: None** to make it
  **Close to full**. A banner says the phone is nearly out of storage,
  with only **Dismiss**; readings still save. Tap again for **Full**. The
  banner now says phone storage is full, with the time readings stopped
  being saved, while the heart rate keeps updating below it. Tap the button
  back to **None**: within 5 seconds the banner goes. Tap it to **Full**
  again, **Dismiss** the banner, tap to **None**, wait 5 seconds, then tap
  through to **Full**: the banner comes back.

## Milestone 4: Real BLE on Android

The Milestone 3 checks, on an Android phone. Where Android differs from iOS,
the check says so.

### Launch and demo data

- [ ] **Launch and demo data:** as on iOS.

### Finding a strap

- [ ] **First scan asks for permission:** tap **Find strap**. Android asks
  whether PulseLink may find and connect to nearby devices. Allow it. The
  picker says it's looking for heart-rate straps.
- [ ] **Strap listed:** the strap appears by name within a few seconds.
- [ ] **Tips:** as on iOS, after about 15 seconds.
- [ ] **Already connected:** connect the strap to another app on the phone,
  then open the picker. The strap is listed with a green check. Android only
  knows it's a heart-rate strap if this phone has connected to it before, so
  if it's missing, connect to it once in PulseLink and try again.
- [ ] **Bluetooth off while scanning:** turn Bluetooth off in Quick Settings
  with the picker open. It says "Bluetooth is off". Turn it back on, and
  scanning resumes by itself.
- [ ] **Scan limit:** open and close the picker six times within 30 seconds.
  The sixth time, the strap may take up to 30 seconds to appear, but it does
  appear. (Without the throttle, Android would silently find nothing.)
- [ ] **Closing stops the scan:** close the picker. No strap is connected,
  and the live screen still shows what it did before: "No strap connected",
  or demo data.

### Connecting and live data

- [ ] **Connect, skin contact, battery:** as on iOS.

### Failures

- [ ] **Strap disconnected, can't reach the strap, not a heart-rate strap,
  Bluetooth off:** as on iOS.
- [ ] **Permission refused:** reinstall the app, tap **Find strap**, and
  choose **Don't allow**. The picker says "Bluetooth permission needed", with
  an **Open Settings** button. Close and reopen the picker: Android asks once
  more. Refuse again, and from then on Android refuses without asking, and
  the picker says the same.
- [ ] **Open Settings:** tap **Open Settings**. PulseLink's App info page
  opens. Under **Permissions > Nearby devices**, choose **Allow**, then go
  back. The open picker starts scanning by itself; Android doesn't restart
  the app, as iOS does.
- [ ] **Android 12:** if you have a phone on Android 12, connect and check
  live bpm and battery there too. Android 13 changed the Bluetooth calls the
  app uses, so both versions take different paths.

### Debug override

- [ ] **On a real strap:** as on iOS.

## Milestone 5: Apple Watch app

### Setup

- An iPhone and its paired Apple Watch, with Developer Mode on in the
  watch's Settings > Privacy & Security.
- Run the phone app from Xcode or `flutter run`. The watch app comes with
  it: the iPhone installs it on the watch, which can take a minute. If it
  doesn't appear, install it from the Watch app on the iPhone (My Watch >
  PulseLink Debug, for a debug build), or run the `PulseLinkWatch` scheme
  from Xcode. Each build's watch app talks only to the phone app of the
  same build (debug, profile or release).
- Demo data is enough for every check except the last section: switch to
  it on the phone first (long-press the title, then
  **Data source: Real strap**).

### Live data

- [ ] **Live:** open the watch app with the phone app showing demo data.
  The watch shows "Demo", the same bpm as the phone, and "Updated" with
  the time, changing about once a second.
- [ ] **Stale:** close the phone app. About 10 seconds after the last
  reading, the bpm dims and the watch says "No data from strap" and "Last
  reading" with its time.
- [ ] **Latest state on launch:** with the phone app still closed, close and
  reopen the watch app. It shows the same stale reading straight away, not
  "Open PulseLink on your iPhone".
- [ ] **Phone app back:** open the phone app again. The watch shows
  "Waiting for heart-rate data…", then live data within a few seconds.

### Reachability

- [ ] **No flash:** lower your wrist, wait for the screen to dim, and raise
  it, a few times. "iPhone not reachable" doesn't appear, even briefly.
- [ ] **iPhone out of reach:** turn on Airplane Mode on the iPhone. About 5
  seconds later, the watch shows "iPhone not reachable" over the last state,
  and the reading goes stale. Turn Airplane Mode off: the banner goes and
  live data returns.

### What the phone shows, on the watch

- [ ] **Debug override:** on the phone, long-press the title and step
  through the overrides. Within a second or two, the watch shows the match:
  "No skin contact", "Strap connected, no heart rate yet" (0 bpm), "Strap
  reading out of range", or a stale reading for no data. **None** brings
  back the live bpm.
- [x] **Not saving:** on the phone, set **Disk space override** to **Full**.
  Within a second or two, the watch shows "Not saving on iPhone" under the
  heart rate, which keeps updating. Set it back to **None**: the line goes
  within about 5 seconds.
- [ ] **With a strap:** pick a strap on the phone. The watch's "Demo" tag
  goes, and it shows the strap's bpm. Take the strap's battery out: the
  watch shows "Strap disconnected" with the last reading dimmed.

### Known issue

Installing a new build of the iPhone app from Xcode can remove the watch
app from the watch. Not yet explained: the builds embed the watch app
correctly, signed, with matching versions. Tabled for now. When it happens,
note whether it comes back by itself, and whether the Watch app on the
iPhone shows PulseLink with an Install button.

## Milestone 6: Hardening and Enhancements

### Builds side by side

- [ ] **Three builds:** install a Debug, a Profile and a Release build on
  the same phone. All three appear, as **PulseLink Debug** (grey icon),
  **PulseLink Profile** (green) and **PulseLink** (white), and each opens
  and runs by itself. On an iPhone, each brings its own watch app, with the
  same icon.
- [ ] **Ad Hoc install:** export a Profile or Release IPA (see "iOS Ad Hoc
  builds" in the README), install it on an iPhone, then install its watch
  app from the Watch app on the iPhone. Both open, and the watch shows what
  the phone shows.

### Release builds

Release builds never show simulated or debug data. Install a Release build
(see "iOS Ad Hoc builds" in the README, or `flutter run --release` on
Android) and check:

- [ ] **No demo data:** the app opens on "No strap connected", with a
  **Find strap** button.
- [ ] **No debug override:** long-pressing the title shows no override
  buttons, so there's no way to switch to demo data.
- [ ] **Watch:** with the iPhone app open, the watch shows "No strap
  connected" and "Pick one in PulseLink on your iPhone", with no "Demo" tag.
- [ ] **A real strap:** pick a strap. A live bpm arrives, on the phone and
  the watch, as in a debug build.
- [ ] **Icon:** the red heart on white, on the phone and the watch, while a
  debug build installed alongside has it on grey.
- [ ] **iPhone icon appearances:** long-press the Home Screen and choose
  Edit > Customize. The icon follows Dark (near-black, with the trace cut
  out of the heart), Clear and Tinted.
- [ ] **Android themed icon:** with themed icons on (in the launcher's
  wallpaper and style settings), the icon turns into a tinted heart with the
  trace cut out.

### Logs

See "Logs and error reporting" in the README for where each kind of log
goes. Run a debug build with `flutter run`, and open DevTools' Logging view.

- [ ] **Dart:** state changes appear under `bloc`. Connect a strap, then
  take its battery out: "The strap disconnected" appears under `ble`. With
  a watch, how delivery is going appears under `watch`.
- [ ] **Android:** in Logcat, filtered on the tag `LeConnection`, the same
  drop shows "The strap disconnected with status …" at the Info level.
- [ ] **Uncaught errors** (optional): on the unmerged `feat/CrashTest`
  branch, tap the Bluetooth button in the app bar. A severe entry under
  `uncaught` names `CrashTestException`.

iOS logs only errors that shouldn't happen, and a few WatchConnectivity
events, so there's nothing to provoke there. Its Bluetooth-reset handling
can't be checked by hand either: iOS restarts Bluetooth only on its own.

## Milestone 8: Polish and portfolio

Milestone 8 added no features beyond the version label, but it rewired the
native Bluetooth code twice: on iOS, scanning and connecting moved onto
`BleActor` and send to Dart through `DartEvents`; on both platforms, each
decision while connecting and streaming moved into a pure, unit-tested
type. The glue around those types only runs with a real strap, so this
section checks that nothing changed, on an iPhone with its watch and on an
Android phone, with a debug build.

### Connect and stream, again

- [ ] **Scan:** **Find strap** lists the strap by name within a few
  seconds.
- [ ] **Connect:** picking it shows a live bpm within a few seconds, with
  "Updated" and the time, and the skin-contact chip.
- [ ] **Battery:** the strap's battery level appears once connected.
- [ ] **No skin contact:** loosen the strap until it loses contact. The
  "No skin contact" chip shows, with no bpm.
- [ ] **Strap dropped:** take the strap's battery out. "Strap disconnected"
  shows at once, with **Try again**, and no bpm.
- [ ] **Try again:** put the battery back and tap **Try again**. The bpm
  comes back.
- [ ] **Bluetooth off:** with the strap connected, turn Bluetooth off in
  Control Center or the quick settings. "Strap disconnected" shows at once.
  Tap **Try again**: "Bluetooth is off" shows. Turn it back on and tap
  **Try again**: the bpm comes back.
- [ ] **Not reachable:** with no strap nearby, pick one from an earlier
  scan, or turn the strap off right after picking it. After about
  10 seconds the app shows "Can't reach the strap", with advice.

### Watch

- [ ] **Watch:** with a strap connected, the watch shows the same bpm and
  "Updated" time, and "Strap disconnected" when the strap drops.

### Version label

- [ ] **Version label:** "App Version: 2.0.0 (3)", or the version being
  built, shows under the disclaimer on the phone's live screen. The watch
  app has no version label.

## Milestone 9: Database security

What [docs/security.md](security.md) promises that only a device shows:
the real file encrypted, and kept out of backups. Use a debug build, so the
app's container can be read. The app opens the database at launch, to
delete old readings, so launching it is enough to create the file.

- [x] **iOS file encrypted:** launch the app, then download the app's container (Xcode > Window > Devices and
  Simulators > the app > Download Container). In
  `AppData/Library/Application Support/database/`, `pulselink.sqlite` exists
  and doesn't open in `sqlite3` ("file is not a database"), and its first
  bytes aren't "SQLite format 3".
- [x] **iOS out of backups:** in the downloaded container, the `database`
  folder is excluded from backup:
  `xattr -l` on it lists `com.apple.metadata:com_apple_backup_excludeItem`.
- [x] **Android file encrypted:** launch the app, then `adb exec-out run-as
  com.jpeckner.pulselink.debug cat files/database/pulselink.sqlite >
  pulselink.sqlite`, then `sqlite3 pulselink.sqlite .tables` fails with
  "file is not a database".
- [x] **Android no backups:** `adb shell bmgr backupnow
  com.jpeckner.pulselink.debug` reports the package isn't eligible for
  backup.
- [x] **Reopens after a relaunch:** force-quit the app and open it again
  with `flutter run` attached. DevTools' Logging view shows nothing under
  `readings` starting "Couldn't", and no "Deleted a database with no key":
  the key was found and fit the file.

## Milestone 9: Stored readings and history

### Tabs

- [x] **Switching:** the app opens on **Live**. With demo data on, tap
  **History**, wait a few seconds, then tap **Live**: the bpm is current,
  and the demo data is still on.
- [x] **Picker over the tabs:** tap **Find strap**. The picker covers the
  tab bar. Go back, by the back button and by swiping (iOS) or the system
  back gesture (Android): the Live tab shows, as it was.

### Chart

- [x] **Follows new readings:** with a strap or demo data on, open
  **History**. The hour's line grows by a reading a second at the right edge.
- [x] **20 minutes:** with a strap connected, keep PulseLink on screen for 20
  minutes. **History** shows the whole time, with no gap unless the strap
  dropped.
- [x] **Survives a restart:** force-quit the app and open it again. History
  shows the readings from before, with nothing connected.
- [x] **Gaps:** take the strap out of range for a minute, then reconnect.
  The line breaks, with nothing drawn across it but shading, and **Gaps**
  lists **Connection lost** with the times.
- [ ] **Gap across an edge:** go back to an hour that starts or ends during a
  gap. The shading reaches the edge of the chart, no further, and **Gaps**
  lists the whole gap.
- [x] **Ranges:** **Day** and **Week** show the same readings by the minute,
  with a band around the line. The arrows go back in time and forward again,
  stopping at now.
- [x] **Touch:** drag along the chart. The numbers and times follow your
  finger, and scrolling up and down still works.
- [x] **Demo label (debug build):** with demo data on, **History** shows a
  "Demo" badge. Go back to an hour with only a strap's readings, or none:
  the badge goes. Turn demo data off: it stays while the chart still
  includes demo readings.
- [ ] **Speed:** with days of readings stored, **Week** opens within a couple
  of seconds, and the Live tab stays smooth meanwhile.

### A full phone

The debug buttons only fake a full disk. This fills a real one, which is the
only way to see the phone's own errors. Use a debug build with demo data
rather than the app you wear a strap with: on a full phone, PulseLink
deletes its oldest hour of readings to make room.

- [x] **Nearly full:** with demo data on and several minutes stored, fill the
  phone with large files, such as videos, until under 500 MB is free. Leave
  PulseLink and come back: the banner says the phone is nearly out of
  storage, and **History** still grows.
- [x] **Full:** fill the rest. The banner says phone storage is full and since
  when, the heart rate keeps updating, and the app doesn't crash. It can take
  a while: PulseLink makes room for itself first.
- [x] **Catches up:** delete the files and come back to PulseLink. The banner
  goes within a minute, and **History** shows the readings from while the
  phone was full. The only gaps are from when PulseLink wasn't on screen.
- [x] **Relaunch while full:** fill the phone again, force-quit PulseLink and
  open it. It opens, and **History** still shows what was stored before.

## Run log

| Date | Build (commit) | Phone and OS | Strap | Result |
| --- | --- | --- | --- | --- |
| 2026-11-15 | 68e2e19 (Milestone 4 epic plus the shelved background branch) | Samsung Galaxy A36 5G, Android 16 | COOSPO Armband Heart Rate Monitor | Pass: scanning, connecting, live bpm, battery and background streaming, checked before this checklist was written |
| 2026-11-15 | 6b4f5e5 (Milestone 5 epic) | iPhone 17 Pro Max, iOS 27.0.1, with Apple Watch Series 9, watchOS 27.0.1 | None (demo mode) | Pass, except that "iPhone not reachable" flashed each time the wrist was raised; checked before this checklist was written |
| 2026-11-15 | 4877cf4 (the reachability fix) | iPhone 17 Pro Max, iOS 27.0.1, with Apple Watch Series 9, watchOS 27.0.1 | None (demo mode) | Pass: no flash on raising the wrist |
| 2026-11-24 | e8049da (Milestone 6 epic) | iPhone 17 Pro Max, iOS 27.0.1, with Apple Watch Series 9, watchOS 27.0.1 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 6 checks, including the three builds side by side, the Ad Hoc install, the Release build with a real strap on the phone and the watch, and the logs |
| 2026-11-24 | e8049da (Milestone 6 epic) | Samsung Galaxy A36 5G, Android 16 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 6 checks, including the three builds side by side, the Release build with a real strap, the themed icon, and the logs |
| 2026-12-15 | d3a29f9 (Milestone 8 epic) | iPhone 17 Pro Max, iOS 27.0.1, with Apple Watch Series 9, watchOS 27.0.1 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 8 checks, connecting and streaming after the native Bluetooth refactors, the watch following along, and the version label, which shows on the phone only |
| 2026-12-15 | d3a29f9 (Milestone 8 epic) | Samsung Galaxy A36 5G, Android 16 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 8 checks, connecting and streaming after the native Bluetooth refactors, and the version label |
| 2026-12-31 | 47c0253 (Milestone 9 epic) | iPhone 17 Pro Max, iOS 27.2.1, with Apple Watch Series 9, watchOS 27.0.1 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 9 checks, including 20 minutes with a strap and a dropped connection shown as a gap, and "Not saving" on the watch. Not run: the chart's speed with days of readings |
| 2026-12-31 | 47c0253 (Milestone 9 epic) | Samsung Galaxy A36 5G, Android 17 | COOSPO Armband Heart Rate Monitor | Pass: the Milestone 9 checks, including 20 minutes with a strap and a dropped connection shown as a gap. Not run: the chart's speed with days of readings |
