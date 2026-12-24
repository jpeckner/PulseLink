# PulseLink architecture

How the phone app, the Apple Watch app and the link between them fit
together, as of Milestone 8. Update it when a milestone changes a component
or a message; Milestone 7 will add the connection state machine, and
Milestone 11 the watch's start and stop commands.

The diagrams show the live path: a real strap, the real platform channels and
a real watch. Swap points, where a demo, debug or test component takes a live
one's place, are drawn as dashed amber boxes on dotted arrows, and listed in
a table after each diagram.

Arrows read "uses" or "sends to" unless labelled.

## 1. Phone app: Flutter (Dart)

Dart is in four layers. Each depends only on the layer below it, and each
data-layer component sits behind an interface, so it can be swapped for a
fake.

```mermaid
flowchart TB
  subgraph ROOT["Composition root · lib/main.dart, lib/app/composition.dart"]
    main["main() + releaseApp / debugApp<br/>initializes the Flutter binding,<br/>builds every object below and<br/>passes it in through constructors"]
  end

  subgraph UI["Widgets · lib/app, lib/ui"]
    app["PulseLinkApp<br/>MaterialApp.router, with the GoRouter<br/>pulseLinkRouter makes: a typed route<br/>per screen"]
    tabs["HomeTabsScreen<br/>tab bar: Live · History,<br/>each keeping its screens"]
    history["HistoryScreen<br/>HeartRateChart: an hour, a day or a week<br/>owns a ReadingsChartCubit"]
    live["LiveHeartRateScreen<br/>No strap connected · Find strap<br/>bpm readout · Updated or stale<br/>skin-contact chip · battery"]
    problem["ProblemView<br/>why there's no heart rate,<br/>Try again · Open Settings"]
    disclaimer["DisclaimerBanner<br/>not a medical device"]
    storageBanner["StorageWarningBanner<br/>above the heart rate: readings not saved,<br/>Retry now · Dismiss; or nearly full, Dismiss"]
    picker["StrapPickerScreen<br/>owns a StrapPickerCubit"]
  end

  subgraph STATE["State · lib/blocs"]
    lhr["LiveHeartRateCubit<br/>noStrap · waiting · reading with isStale · connectionFailed<br/>stale 10 s after the sample's timestamp"]
    battery["StrapBatteryCubit<br/>BatteryLevel or unknown"]
    storageWarning["StorageWarningCubit<br/>none · nearlyFull · notSaving with reason, since and limit<br/>dismissed until worse, back, or an hour on"]
    chartCubit["ReadingsChartCubit<br/>range and times shown, with<br/>loading · loaded with HeartRateHistory · failed"]
    pickerCubit["StrapPickerCubit<br/>scanning with straps found · failed"]
    selection["StrapSelection<br/>switches to the picked strap,<br/>restarts the live cubit"]
    sync["WatchSync<br/>iOS only · not a Cubit<br/>sends each change to the watch,<br/>with whether readings are saved"]
  end

  subgraph DATA["Data · lib/data, behind interfaces"]
    switchable["SwitchableStrapDataSource<br/>StrapDataSource: owns the current source,<br/>none at launch · hands every sample<br/>to ReadingRecorder"]
    recorder["ReadingRecorder<br/>stores each sample, and when<br/>samples start, are lost or stop,<br/>queued in memory until it can be"]
    ble["BleStrapDataSource<br/>StrapDataSource: a real strap<br/>HeartRateMeasurementParser reads 0x2A37"]
    scanner["BleStrapScanner<br/>StrapScanner"]
    settings["PlatformAppSettings<br/>AppSettings"]
    bridge["PigeonWatchBridge<br/>WatchBridge"]
    store["DriftReadingStore<br/>ReadingStore: SQLite through drift,<br/>on a background isolate,<br/>encrypted (EncryptedDatabase)"]
    secrets["PlatformSecretStore<br/>SecretStore: Keychain or Keystore,<br/>holds the database key"]
    retention["ReadingRetention<br/>deletes readings after 30 days,<br/>as new ones are stored"]
    lowStorage["LowStorageMonitor<br/>nearly full under 500 MB free,<br/>until over 750 MB, through<br/>PlatformDeviceStorage (DeviceStorage)"]
  end

  subgraph CHANNELS["Platform channels · Pigeon contracts in pigeons/"]
    bleApi["ble_api<br/>streams: scanForHeartRateStraps, strapEvents<br/>calls: connect, disconnect"]
    settingsApi["app_settings_api<br/>openAppSettings"]
    storageApi["device_storage_api<br/>availableBytes"]
    watchApi["watch_api · no Android side<br/>sendLiveSnapshot, updateApplicationContext"]
  end

  native["Native code<br/>see section 2"]

  main --> app
  main -- "on iOS" --> sync
  main --> retention
  app --> tabs
  tabs --> live
  tabs --> history
  history --> disclaimer
  history --> chartCubit
  chartCubit --> store
  live --> problem
  live --> disclaimer
  live --> storageBanner
  storageBanner -- "reads state" --> storageWarning
  storageWarning -- "follows its ReadingRecorder" --> switchable
  storageWarning -- "follows" --> lowStorage
  lowStorage -- "follows saves" --> store
  lowStorage --> storageApi
  live -- "Find strap" --> picker
  live -- "reads state" --> lhr
  live -- "reads state" --> battery
  picker -- "reads state" --> pickerCubit
  picker -- "strap picked" --> selection
  problem -- "Open Settings" --> settings
  selection --> switchable
  selection -- "restart" --> lhr
  lhr --> switchable
  battery --> switchable
  pickerCubit --> scanner
  sync -- "follows state" --> lhr
  sync -- "follows its ReadingRecorder" --> switchable
  sync --> bridge
  retention -- "follows saves, deletes" --> store
  store -- "database key" --> secrets
  switchable -- "each sample, start and stop" --> recorder
  recorder -- "stores" --> store
  switchable -- "current source" --> ble
  ble --> bleApi
  scanner --> bleApi
  settings --> settingsApi
  bridge --> watchApi
  bleApi --> native
  settingsApi --> native
  storageApi --> native
  watchApi --> native

  fake["FakeStrapDataSource<br/>debug and profile builds: demo data,<br/>from the override's data toggle"]:::swap
  override["DebugOverrideStrapDataSource<br/>debug and profile builds: wraps each<br/>source switched to, before storing, to fake readings"]:::swap
  overrideUi["DebugOverrideCubit + DebugOverrideButtons<br/>debug and profile builds: long-press the title<br/>data toggle · skin contact · condition · disk space"]:::swap
  demoSelection["DemoSelection + DemoBadge + DemoWatch<br/>debug and profile builds: where the heart rate<br/>comes from (HeartRateSource), in place of<br/>StrapSelection; labels the phone and the watch"]:::swap
  fake -. "swap-in" .-> switchable
  override -. "wraps each source in" .-> switchable
  overrideUi -. "drives" .-> override
  overrideUi -. "data toggle: demo data or no strap" .-> demoSelection
  demoSelection -. "replaces" .-> selection
  overrideUi -. "shown on" .-> live

  classDef swap stroke:#c77d12,stroke-width:2px,stroke-dasharray:6 4
```

| Layer | Component | What it does |
| --- | --- | --- |
| Root | `main()` | Creates the app's one `TrackerService`, which it passes to everything that reports errors. Installs `UncaughtErrorReporter` first, which reports any error nothing else caught (a bug, never an expected failure) to `TrackerService` as fatal, while keeping Flutter's own handling. Then gathers the platform's pieces (`AppPlatform`), then builds the app once: `releaseApp` in release builds, or `debugApp` in debug and profile builds, which adds demo data and the debug override. Gives `WatchSync` a bridge on iOS only, through an exhaustive switch on the platform. |
| Widgets | `pulseLinkRouter` | Makes the app's `GoRouter`, once, passing each screen its dependencies through its constructor and what it opens as callbacks, so screens never use the router. Paths and typed pushes come from the route classes in `lib/app/routes.dart`, through `go_router_builder`. A link to an unknown path only opens the app: what's showing stays, or the live screen opens if the link launched it. |
| Widgets | `HomeTabsScreen` | The tab bar, with a tab per `HomeTab`: Live and History. A `StatefulShellRoute` keeps each tab's screens, and their state, while the other shows. The strap picker opens over the tab bar, so it never goes on scanning behind another tab. |
| Widgets | `HistoryScreen` | The History tab: a chart of every stored reading (`HeartRateChart`, drawn with `fl_chart`), an hour, a day or a week at a time, with each gap and its reason listed below. An empty stretch and a failure to read look different, and a failure has Try again. |
| Widgets | `LiveHeartRateScreen` | Shows the cubits' state. Holds no logic beyond choosing what to draw. |
| Widgets | `StrapPickerScreen` | Lists straps while scanning. Its `BlocProvider` creates the picker cubit and closes it with the screen. |
| State | `LiveHeartRateCubit` | Turns the source's samples, failures and connection drops into screen state. A timer marks a reading stale 10 seconds after its timestamp. |
| State | `ReadingsChartCubit` | Reads the chart's stretch of time from `ReadingStore`: every reading for an hour, each minute for a day or a week. While it shows the latest, it follows `addResults` and reads only what's new, no more often than would move the chart by a pixel. It reads nothing while another tab shows, and afresh when its tab shows again. |
| State | `StorageWarningCubit` | What the storage banner says, from `ReadingRecorder`'s status and `LowStorageMonitor`: readings not being saved (storage full, or another failure), and whether the earliest will soon be, or are being, lost; or, while they're saved, that the phone is nearly full. Dismissing hides the warning showing now; it comes back when it gets worse, clears and returns, or an hour later if it goes on. Retry now asks the recorder to save. `StorageWarningBanner`, a `MaterialBanner` above the heart rate, shows it. |
| State | `StrapBatteryCubit` | The strap's battery level, kept apart so a battery update doesn't redraw the readout. |
| State | `StrapSelection` | Switches the switchable source to the picked strap, then restarts the live cubit. Release builds only; debug and profile builds use `DemoSelection` (`lib/blocs/debug/`), which also switches to demo data and back to no strap, and holds the `HeartRateSource` that labels demo data. |
| State | `WatchSync` | Sends a snapshot of the live state to the watch at start and on each change (section 3), with whether `ReadingRecorder` is saving readings. |
| Data | `SwitchableStrapDataSource` | Owns whichever `StrapDataSource` is current, so the cubits never change source themselves. Starts with none, reporting no strap until one is picked. Where readings enter the store: hands every sample from the current source to `ReadingRecorder`, and records when samples are lost, stop or switch. In debug and profile builds it wraps each source in the debug override first, so what that fakes is stored and shown like real data. |
| Data | `ReadingRecorder` | Stores each sample, and when readings start, are lost or stop, without holding up the screen, which shows samples as they arrive. What can't be stored waits in memory, in order, in an `UnsavedQueue` (at most 4 hours' worth), and is stored a batch at a time: one save at a time, tried again 5 seconds after a failure, doubling to once a minute, and as the app leaves or comes back to the foreground, never within 5 seconds of a failure. `statuses` says whether it's keeping up. Never says where a sample came from: in debug and profile builds, the store's `DebugDemoMarker` notes demo data as each sample arrives, through `ReadingStore.pendingReading`. |
| Data | `LowStorageMonitor` | Whether the phone is nearly full: under 500 MB free, and not again until over 750 MB, so the warning doesn't flicker. Checks at launch, as the app returns to the foreground, as soon as a save finds storage full, and otherwise at most every 15 minutes as readings are saved, following `ReadingStore.addResults`, with no timer. One check at a time. |
| Data | `PlatformDeviceStorage` | The free space through `device_storage_api`: iOS's `volumeAvailableCapacityForImportantUsage`, which counts space the system would clear for the app, and Android's `StatFs`. A channel failure is reported and comes back as no answer, which leaves the last one standing. |
| Data | `ReadingRetention` | Deletes readings older than 30 days at launch, then at the first reading stored at least a day after the last deletion, following `ReadingStore.addResults`. |
| Data | `BleStrapDataSource` | The strap through `ble_api`. Parses raw Heart Rate Measurement bytes in exactly one place. Expected failures come back as typed results, never exceptions. |
| Data | `PigeonWatchBridge` | The watch through `watch_api`. Turns platform errors into a `WatchDeliveryResult`. |
| Data | `DriftReadingStore` | Every reading and connection event in SQLite, through drift (`lib/data/drift/`). Turns what the database throws into a `ReadingStoreResult`, with storage full as its own case. On a full disk it deletes one batch of the oldest readings to make room, in journal space `PulseLinkDatabase.reserveJournalSpace` set aside while there was some. Stores a batch of pending readings and events in one transaction, reports each save's result on `addResults`, and leaves out, and reports, any stored row that isn't a valid reading. Rows don't say where they came from: debug and profile builds mark demo data in tables of its own through `DebugDemoMarker`, the debug-only `RowMarker` `debugApp` passes; `releaseApp` passes none. Its database is an `EncryptedDatabase`, which `DatabaseKeys` unlocks with a key from `SecretStore` (docs/security.md). For long ranges, `heartRateByMinute` gives each minute's lowest, average and highest, worked out in SQL. |
| Data | `PlatformSecretStore` | The database key, in the iOS Keychain (after first unlock, this device only) or encrypted under an Android Keystore key, through `flutter_secure_storage`. Platform errors come back as typed results. |
| Data | `TrackerService` | Where errors are reported from: fatal from `UncaughtErrorReporter`, non-fatal from `AppBlocObserver`, from the platform-channel failures `BleStrapDataSource`, `PlatformAppSettings`, `PlatformDeviceStorage` and `PigeonWatchBridge` catch, and from database failures `DriftReadingStore` catches. Logs through `dart:developer` for now; a crash reporting service, and Milestone 7's in-app debug log, would plug in there. Expected failures and normal events, such as a malformed packet, aren't errors: they're noted through its `logInfo()`, by `AppBlocObserver`, `BleStrapDataSource`, `WatchSync`, `ReadingRecorder` and `ReadingRetention`. |

### Swap points

| Interface or slot | Live | Swap-ins |
| --- | --- | --- |
| `StrapDataSource` (current source) | none at launch, then `BleStrapDataSource` | `FakeStrapDataSource`, demo data in debug and profile builds only (`lib/data/debug/`). Tests: `StubStrapDataSource`, `FailingStrapDataSource`. |
| `StrapDataSource` (what the cubits see) | `SwitchableStrapDataSource` | In debug and profile builds, `DebugOverrideStrapDataSource` wraps each source it switches to, through its `wrap` hook, to fake skin contact, a bpm of 0, an implausible bpm or no data on demand. `DebugOverrideSettings` holds what the buttons set, so it carries across switches. |
| Debug controls | none in release | `DebugOverrideCubit` and `DebugOverrideButtons`, shown by long-pressing the title; the first button switches between demo data and real data, and the last fakes a nearly full disk through `DebugDeviceStorage` (100 MB free), or a full one through `DebugDiskSpaceStore`, which wraps the `ReadingStore` above the real one, so no real readings are deleted to make room. `DemoBadge`, passed to the screen as its `debugBadge`, shows "Demo" in the app bar. `kReleaseMode` leaves them, and demo data, out of release builds, and the pre-merge checks look for them in the binaries. |
| Demo label on the watch | none in release | `PigeonDemoWatch` (`lib/data/watch/debug/`) sends the `HeartRateSource` over its own Pigeon API, `DemoWatchApi`, which only Swift builds with the `DEMO_DATA` condition (Debug and Profile) compile. The phone adds it to each message as a `source` key, and the watch shows a "Demo" tag. Release builds have neither the API nor the key. |
| Demo marks | none in release | `DebugDemoMarker`, which marks what's stored while demo data is on, in the `demo_readings` and `demo_connection_events` tables. It creates them itself, with the first demo row, so release databases never have them. `DebugDemoReadings` reads them back, and `DemoHistoryBadge` shows "Demo" in the History tab's app bar while its chart includes any. |
| `StrapScanner` | `BleStrapScanner` | Tests: `StubStrapScanner`. |
| `AppSettings` | `PlatformAppSettings` | Tests: `StubAppSettings`. |
| `DeviceStorage` | `PlatformDeviceStorage` | `DebugDeviceStorage` in debug and profile builds, for the Disk space override. Tests: `StubDeviceStorage`, which answers a chosen free space and can hold or fail its answer. |
| `SecretStore` | `PlatformSecretStore` | Tests: `FakeSecretStore`, which can be unreadable or fail writes. |
| `WatchBridge` | `PigeonWatchBridge` | Tests: `FakeWatchBridge`, which records snapshots and can fail before or after returning a future. |
| `ReadingStore` | `DriftReadingStore` on an encrypted file in the app's Application Support folder | Tests: `DriftReadingStore` on an in-memory database, and `RecordingReadingStore`, which records each change and answers with a chosen result. |
| `TrackerService` | the one `main()` creates, a required constructor argument wherever errors are reported | Tests: `RecordingTrackerService`, which records each error. |
| Clock | system clock | Tests: `package:clock` with a fixed or fake-async clock, for staleness and `sentAt`. |

## 2. Phone app: native code

Each Pigeon contract has a generated handler that native code implements.
On both platforms the Bluetooth work runs off the main thread, and only the
last step, sending to Dart, runs on it, since it's the only thread Flutter
accepts messages on. On iOS, `CentralScan` and `StrapConnection` run on
`BleActor`, a serial queue CoreBluetooth also calls back on, and send to
Dart through `DartEvents`, which hops to the main thread in order. On
Android, GATT and scan callbacks arrive on background threads and post to
the main looper.

Errors that shouldn't happen, such as a call off the main thread or a
permission revoked after it was checked, go to an `ErrorTracker`, the native
counterpart of Dart's `TrackerService`. `AppDelegate` creates the iPhone
app's (`OSLogTracker`, unified log) and `MainActivity` Android's
(`LogcatTracker`), and each passes it to everything below that reports
errors. It also takes normal events worth noting, through `logInfo()`,
and on Android expected failures, through `logWarning()`. It works on any thread, so it doesn't send to Dart. Expected
failures go back to Dart as typed results instead.

```mermaid
flowchart LR
  channels["Pigeon channels<br/>ble_api · app_settings_api ·<br/>device_storage_api · watch_api"]

  subgraph IOS["iOS · ios/Runner (Swift)"]
    appDelegate["AppDelegate<br/>registers every handler"]
    iScanner["BleStrapScanner"]
    central["CentralScan · @BleActor<br/>owns CBCentralManager, on BleActor.queue<br/>ScanAction: what to do per Bluetooth state"]
    iLink["BleStrapLink"]
    conn["StrapConnection · @BleActor<br/>one CBPeripheral at a time<br/>ConnectAction, 10 s connect timeout"]
    iSettings["AppSettingsOpener"]
    iSpace["FreeSpaceReader<br/>volumeAvailableCapacityForImportantUsage"]
    watchLink["WatchLink<br/>Pigeon snapshot to HeartRateSnapshot"]
    pws["PhoneWatchSession · @MainActor<br/>WCSession delegate, keeps the latest snapshot"]
  end

  subgraph AND["Android · android/app (Kotlin)"]
    mainAct["MainActivity<br/>registers every handler"]
    aScanner["BleStrapScanner"]
    leScan["LeScan<br/>runtime permissions, ScanAction,<br/>ScanThrottle: at most 5 scan starts in 30 s"]
    aLink["BleStrapLink"]
    leConn["LeConnection<br/>BluetoothGatt, ConnectAction,<br/>ConnectionChange"]
    gattQueue["GattQueue<br/>one GATT operation at a time"]
    aSettings["AppSettingsOpener"]
    aSpace["FreeSpaceReader<br/>StatFs"]
  end

  strap(("Heart-rate strap<br/>service 0x180D<br/>battery 0x180F"))
  watch["Apple Watch app<br/>section 3"]

  channels --> iScanner
  channels --> iLink
  channels --> iSettings
  channels --> iSpace
  channels --> watchLink
  appDelegate -. "registers" .-> iScanner
  iScanner --> central
  iLink --> conn
  watchLink --> pws

  channels --> aScanner
  channels --> aLink
  channels --> aSettings
  channels --> aSpace
  mainAct -. "registers" .-> aScanner
  aScanner --> leScan
  aLink --> leConn
  leConn --> gattQueue

  central -- "scan for 0x180D" --> strap
  conn -- "subscribe 0x2A37, read 0x2A19" --> strap
  leScan -- "scan for 0x180D" --> strap
  gattQueue -- "subscribe 0x2A37, read 0x2A19" --> strap
  pws -- "WatchConnectivity" --> watch
```

| Message | Direction | Shape |
| --- | --- | --- |
| `scanForHeartRateStraps` | native to Dart, a stream while listened to | `BleScanStarted` · `BleStrapFound(id, name, isConnected)` · `BleScanFailed(poweredOff / unauthorized / unsupported)` |
| `connect(strapId)` | Dart to native, async | `BleConnected` · `BleConnectCancelled` · `BleConnectFailed(poweredOff / unauthorized / unsupported / unreachable / notAHeartRateStrap)` |
| `strapEvents` | native to Dart, a stream | `BleHeartRateMeasurement(bytes)` · `BleBatteryLevel(percent)` · `BleStrapDisconnected` |
| `openAppSettings` | Dart to native | `bool`: whether Settings opened |
| `sendLiveSnapshot`, `updateApplicationContext` | Dart to native, iOS only, async | a `WatchHeartRateSnapshot` in, a `WatchDeliveryOutcome` back (section 3) |

There's no native swap-in in the app itself. Swift Testing and JUnit tests
exercise the pure decision types (`ScanAction`, `ConnectAction`,
`WatchSessionState` and the delivery actions, `GattQueue`, `ScanThrottle`,
and the connection's steps: what to do when Bluetooth's state changes,
when services are discovered, when notifications turn on, when a value
arrives and when the strap disconnects) without a phone, and Swift tests pass `RecordingErrorTracker` to check what's
reported, such as when `runOnMainThread` or `BleActor.runOnQueue` has to
move a call to the right thread. They also check that `DartEvents` delivers
events in order, on the main thread.

## 3. Watch app

A native SwiftUI app embedded in the iOS app. It never connects to the strap.
It shows the newest snapshot the phone sent, and works out for itself
whether the reading is stale.

```mermaid
flowchart TB
  wcs["WCSession.default<br/>calls its delegate on a background queue"]

  subgraph WATCHAPP["Watch app · ios/PulseLinkWatch (SwiftUI)"]
    appW["PulseLinkWatchApp<br/>holds the PhoneConnection,<br/>activates it at launch"]
    conn["PhoneConnection · @MainActor, @Observable<br/>snapshot: the newest by sentAt<br/>phoneUnreachableSince"]
    content["ContentView<br/>TimelineView: redraws every second"]
    display["WatchHeartRateDisplay · pure<br/>snapshot + unreachable since + now<br/>to readout, status, source, banner"]
    screen["HeartRateScreen<br/>iPhone not reachable banner · Demo tag<br/>bpm, dimmed when out of date<br/>status line · Last reading"]
  end

  subgraph SHARED["ios/Shared · compiled into both apps"]
    snap["HeartRateSnapshot<br/>dictionary to send, init from dictionary to read"]
    bpm["BeatsPerMinute<br/>only 1 to 250"]
  end

  wcs -- "activation done, context,<br/>message, reachability" --> conn
  conn -- "decodes with" --> snap
  snap --> bpm
  appW --> conn
  appW --> content
  content -- "reads" --> conn
  content --> display
  display --> screen

  previews["Previews<br/>Debug builds only: sample displays"]:::swap
  tests["PulseLinkWatchTests<br/>call receive and reachabilityDidChange directly"]:::swap
  previews -. "swap-in" .-> screen
  tests -. "swap-in" .-> conn

  classDef swap stroke:#c77d12,stroke-width:2px,stroke-dasharray:6 4
```

What the watch shows for each case, worked out by `WatchHeartRateDisplay`:

| Phone status | Latest reading | Number | Status line |
| --- | --- | --- | --- |
| no snapshot yet | | `--` | Open PulseLink on your iPhone |
| receiving | measured, under 10 s old | bpm | Updated 10:04:31 AM |
| receiving | measured, 10 s old or more | bpm, dimmed | No data from strap · Last reading … |
| receiving | unavailable, under 10 s old | `--` | No skin contact / Strap connected, no heart rate yet / Strap reading out of range |
| receiving | unavailable, 10 s old or more | `--` | No data from strap · Last reading … |
| noStrap | none | `--` | No strap connected · Pick one in PulseLink on your iPhone |
| waiting | any or none | last bpm dimmed, or `--` | Waiting for heart-rate data… |
| failed | any or none | last bpm dimmed, or `--` | the phone's title: Bluetooth is off, Can't reach the strap, Strap disconnected… |

On top of any of these: a "Demo" tag in demo mode (debug and profile builds
only, see below), a "Not saving on iPhone" line while the phone can't save
readings (the snapshot's `saveStatus` is `notSaving`; the heart rate still
shows, as on the phone), and an "iPhone not reachable" banner once
WatchConnectivity has reported the iPhone unreachable for 5 seconds in a
row. It reports that for a moment whenever the app wakes,
such as on raising the wrist, and the grace period keeps the banner from
flashing. A reading stamped ahead of the watch's clock counts as 0 seconds
old.

| Swap point | Live | Swap-in |
| --- | --- | --- |
| Data on `HeartRateScreen` | `WatchHeartRateDisplay` from `PhoneConnection` | `#Preview` sample displays, inside `#if DEBUG`; lint and binary checks keep them out of release builds |
| `PhoneConnection`'s input | `WCSession` delegate callbacks | Tests call `receive(_:)`, `reachabilityDidChange(_:at:)` and `decode(_:from:)` directly |
| `PhoneConnection`'s error tracker | `OSLogTracker`, created by `PulseLinkWatchApp` | Tests: `RecordingErrorTracker`, which records each error and info message |
| Time | `TimelineView`'s date | Tests pass a fixed `now` to `WatchHeartRateDisplay` |

## 4. Phone to watch

One-way for now: the phone sends snapshots and the watch only listens.
Start and stop commands from the watch are planned for Milestone 11, and the
message's `kind` field leaves room for them.

Which app each component belongs to:

| Side | Components |
| --- | --- |
| iPhone app, Flutter (Dart) | `LiveHeartRateCubit`, `WatchSync`, `PigeonWatchBridge` |
| iPhone app, native (Swift, `ios/Runner`) | `WatchLink`, `PhoneWatchSession` |
| Both, from Apple | WatchConnectivity: a `WCSession` on each device carries messages between them |
| Watch app (Swift, `ios/PulseLinkWatch`) | `PhoneConnection`, `HeartRateScreen` |
| Both, compiled into each (`ios/Shared`) | `HeartRateSnapshot`, `BeatsPerMinute` |

### One change, end to end

```mermaid
sequenceDiagram
  box iPhone app, Flutter (Dart)
    participant Cubit as LiveHeartRateCubit
    participant Sync as WatchSync
    participant Bridge as PigeonWatchBridge
  end
  box iPhone app, native (Swift)
    participant WLink as WatchLink
    participant Session as PhoneWatchSession
  end
  box Apple, on both devices
    participant WC as WatchConnectivity
  end
  box Watch app (Swift)
    participant Conn as PhoneConnection
    participant Screen as HeartRateScreen
  end

  Cubit->>Sync: new LiveHeartRateState
  Note over Sync: build a snapshot, keep the last reading,<br/>add whether readings are saved,<br/>skip it if only sentAt or staleness changed
  par live message
    Sync->>Bridge: sendLiveSnapshot
    Bridge->>WLink: Pigeon WatchHeartRateSnapshot
    WLink->>Session: sendLive with HeartRateSnapshot
    alt watch app open and in range
      Session->>WC: sendMessage with the dictionary
      WC-->>Conn: didReceiveMessage
    else otherwise
      Note over Session: dropped: never queued,<br/>a newer one will follow
    end
  and application context
    Sync->>Bridge: updateApplicationContext
    Bridge->>WLink: Pigeon WatchHeartRateSnapshot
    WLink->>Session: updateApplicationContext
    alt activated, watch has the app
      Session->>WC: updateApplicationContext with the dictionary
      WC-->>Conn: didReceiveApplicationContext, now or at next launch
    else still activating
      Note over Session: held, set once activation completes
    end
  end
  Session-->>Bridge: WatchDeliveryOutcome
  Bridge-->>Sync: WatchDeliveryResult, logged only when it changes
  Note over Conn: decode, keep only if sentAt is newer
  Conn->>Screen: redraw, with staleness by the watch's clock
```

### Delivery decisions on the phone

`PhoneWatchSession`, in the iPhone app's Swift, reduces the `WCSession`'s properties to one state, then
decides each send from it.

| `WatchSessionState` | Live message | Application context |
| --- | --- | --- |
| `unsupported`: the device can't pair a watch, such as an iPad | drop: `unsupported` | drop: `unsupported` |
| `activating`: not activated yet, or switching watches | drop: `watchUnreachable` | hold: `pending` |
| `noWatchApp`: no paired watch, or it lacks the app | drop: `noWatchApp` | drop: `noWatchApp` |
| `watchAppNotReachable`: app installed, closed or out of range | drop: `watchUnreachable` | update: `sent` |
| `watchAppReachable`: app open and in range | send: `sent` | update: `sent` |

`updateApplicationContext` throwing gives `failed`. In Dart, Pigeon's
`channel-error` (no native handler) becomes `unsupported`, and any other
`PlatformException` becomes `failed`.

Because Dart only sends on a change, the phone also keeps the latest
snapshot and sends it again when the watch side changes:

| Event on the iPhone | What `PhoneWatchSession` (iPhone app, Swift) does |
| --- | --- |
| Activation completes | Sets the latest snapshot as the application context |
| `sessionWatchStateDidChange`: a watch paired or unpaired, the app installed or removed | Sets the latest snapshot as the application context |
| `sessionReachabilityDidChange` to reachable: the watch app opened | Sends the latest snapshot as a live message |
| `sessionDidDeactivate`: the user switched watches | Activates again, which then sets the latest snapshot on the new watch |

And on the watch:

| Event on the watch | What `PhoneConnection` (watch app) does |
| --- | --- |
| Activation completes | Reads `receivedApplicationContext`, if any, and `isReachable` |
| Context or message arrives | Decodes it. Keeps it only if its `sentAt` is newer than the one shown; the same snapshot often arrives both ways. |
| Message can't be decoded | Logs it and keeps showing the last good snapshot |
| Reachability changes | Records when the iPhone became unreachable, or clears it. The banner shows once that's 5 seconds ago. |

### One snapshot, four shapes

The same snapshot changes type at each boundary. Every conversion is
failable on the receiving side, so a malformed message is rejected, not
shown.

| Field | iPhone, Dart domain: `WatchHeartRateSnapshot` | iPhone, Dart to Swift: Pigeon `WatchHeartRateSnapshot` | Both apps' Swift, `ios/Shared`: `HeartRateSnapshot` | Between devices: wire dictionary |
| --- | --- | --- | --- | --- |
| Format | | | | `version`: 1, `kind`: `"heartRateSnapshot"` |
| Sent | `sentAt: DateTime` | `sentAtMillis: int` | `sentAt: Date` | `sentAt`: seconds since 1970, a Double |
| Status | `WatchHeartRateStatus`: noStrap, waiting, receiving, failed with a `StrapConnectionFailure` | `WatchNoStrap`, `WatchWaiting`, `WatchReceiving`, `WatchFailed(WatchStrapFailure)` | `HeartRateStatus`: `.noStrap`, `.waiting`, `.receiving`, `.failed(StrapConnectionFailure)` | `status`: `"noStrap"`, `"waiting"`, `"receiving"` or `"failed"`, plus `failure` when failed |
| Latest reading | `HeartRateSample?`: measured with bpm, timestamp, skin contact and RR intervals, or unavailable with a reason | `WatchMeasuredReading(beatsPerMinute, measuredAtMillis)` or `WatchUnavailableReading(reason, measuredAtMillis)`; skin contact and RR intervals stay on the phone | `HeartRateReading?`: `.measured(BeatsPerMinute, measuredAt:)` or `.unavailable(reason, measuredAt:)` | `latestReading`: absent before the first, otherwise `kind`, `bpm` or `reason`, and `measuredAt` |

Staleness isn't sent at any stage. The watch works it out from
`measuredAt`, so it stays right even when snapshots stop arriving.

### The wire format

What `WCSession` actually carries, as both the message and the application
context:

```text
[
  "version": 1,
  "kind": "heartRateSnapshot",
  "sentAt": 1794000000.0,           // seconds since 1970, by the phone's clock
  "status": "failed",               // or "noStrap", "waiting", "receiving"
  "failure": "connectionLost",      // only when status is "failed"
  "latestReading": [                // absent before the first reading
    "kind": "measured",             // or "unavailable"
    "bpm": 72,                      // only when measured; 1 to 250
    "reason": "noSkinContact",      // only when unavailable
    "measuredAt": 1793999998.5
  ]
]
```

| Key | Values |
| --- | --- |
| `status` | `noStrap`: no strap picked on the phone · `waiting`: starting up or connecting · `receiving`: readings are arriving · `failed`: see `failure` |
| `failure` | `bluetoothOff` · `bluetoothUnavailable` · `bluetoothPermissionDenied` · `strapUnreachable` · `notAHeartRateStrap` · `connectionLost` |
| `latestReading.kind` | `measured` · `unavailable` |
| `latestReading.reason` | `noSkinContact` · `zeroBeatsPerMinute` · `implausibleBeatsPerMinute` |

The watch rejects the whole snapshot for any other `version` or `kind`, an
unknown code, a missing or mistyped field, or a bpm outside 1 to 250. It
ignores keys it doesn't know.

Debug and profile builds add one: `source`, `"strap"` or `"demo"`, so the
watch can tag demo data. Only Swift built with the `DEMO_DATA` compilation
condition (the Debug and Profile configurations) writes or reads it, so
release builds of both apps have no notion of demo data at all. Dart sends
it separately, through `DemoWatchApi`, rather than in the snapshot. On a
switch, the phone resends the latest snapshot, relabelled and stamped now,
and leaves out the reading from the other source until a new one arrives.

### Delivery results

What comes back to Dart, on the iPhone, for each send. `WatchSync` logs a result only when
it differs from the last one, so a closed watch app doesn't log every
second.

| `WatchDeliveryResult` | Meaning |
| --- | --- |
| `sent` | Handed to WatchConnectivity |
| `pending` | Application context held until the session is activated |
| `watchUnreachable` | Live message dropped: the watch app is closed, out of range, or the session isn't activated yet |
| `noWatchApp` | No paired watch, or it doesn't have the app |
| `unsupported` | This device can't talk to a watch, or there's no native handler |
| `failed` | WatchConnectivity refused it, or another platform error |

## 5. Connect and stream

From picking a strap to a bpm on screen, then what happens when readings
stop or the strap drops. This is the iPhone's path; Android's differs only
inside the native code, noted after the diagram. Every arrow between Dart
and native code is a Pigeon message on `ble_api` (section 2): Dart's calls
and their replies go through `BleStrapLink`, and events, which only go from
native code to Dart, through `DartEvents`. Both send to Dart on the main
thread.

### One strap, end to end

```mermaid
sequenceDiagram
  actor User
  box iPhone app, Flutter (Dart)
    participant Live as LiveHeartRateScreen
    participant Sel as StrapSelection
    participant Cubit as LiveHeartRateCubit
    participant Switch as SwitchableStrapDataSource
    participant Src as BleStrapDataSource
    participant Rec as ReadingRecorder
    participant Store as DriftReadingStore
  end
  box iPhone app, native (Swift)
    participant Events as DartEvents (main thread)
    participant Link as BleStrapLink
    participant Conn as StrapConnection (BleActor)
  end
  box The strap
    participant Strap as Heart-rate strap
  end

  User->>Live: picks a strap in StrapPickerScreen
  Live->>Sel: select(strap)
  Sel->>Switch: switchTo(a new BleStrapDataSource)
  Switch->>Rec: stopReceiving(stopped), ignored<br/>if no samples were arriving
  Switch->>Src: listen to samples, connectionLost and batteryLevel
  Note over Switch: disposes the previous source
  Sel->>Cubit: restart()
  Cubit->>Live: waiting
  Note over Cubit,Switch: the cubit has listened to samples and<br/>connectionLost since the app launched
  Cubit->>Switch: start()
  Switch->>Src: start()
  Note over Src: listens to strapEvents first,<br/>so no early measurement is missed
  Src->>Link: connect(strapId)
  Link->>Conn: connect(strapId), moving to BleActor
  Note over Conn: drops any strap it had,<br/>starts the 10 s connect timeout
  Conn->>Strap: connect (retrievePeripherals, then connect)
  Strap-->>Conn: didConnect
  Conn->>Strap: discover services 0x180D and 0x180F
  Conn->>Strap: discover characteristic 0x2A37
  Conn->>Strap: setNotifyValue(true) on 0x2A37
  Strap-->>Conn: notifications on

  alt connected
    Conn-->>Link: connected
    Link-->>Src: BleConnected, replied on the main thread
    Src-->>Switch: started
    Switch-->>Cubit: started
    Conn->>Strap: read battery 0x2A19, and subscribe if it notifies
  else timed out, unreachable, not a heart-rate strap, Bluetooth off or not allowed
    Conn-->>Link: failed(reason)
    Link-->>Src: BleConnectFailed(reason), replied on the main thread
    Src-->>Switch: failed(StrapConnectionFailure)
    Switch-->>Cubit: failed(StrapConnectionFailure)
    Cubit->>Live: connectionFailed: ProblemView with advice and Try again
  end

  loop every notification, about once a second
    Strap-->>Conn: 0x2A37 value
    Conn->>Events: send BleHeartRateMeasurement(bytes)
    Events-->>Src: strapEvents, on the main thread, in order
    Note over Src: stamp with the arrival time, parse once:<br/>a malformed packet is dropped and noted,<br/>never turned into a number
    Src-->>Switch: HeartRateSample
    Switch->>Rec: record(sample)
    Note over Rec: queues it in memory, after a<br/>"receiving" event if it's the first
    Rec->>Store: addAll(queued writes), one save at a time
    Note over Store: one transaction, encrypted,<br/>on drift's background isolate
    Store-->>Rec: done, storageFull or failed
    Note over Rec: on a failure, keeps the writes queued<br/>and retries, waiting longer each time
    Switch-->>Cubit: HeartRateSample
    Cubit->>Live: reading, fresh: restart the 10 s stale timer
    Note over Cubit: WatchSync sends each change on (section 4)
  end

  opt no sample for 10 s
    Cubit->>Live: reading, stale: "out of date", skin contact hidden
  end

  opt the strap drops
    Strap-->>Conn: didDisconnect
    Conn->>Events: send BleStrapDisconnected
    Events-->>Src: strapEvents
    Src-->>Switch: connectionLost
    Switch->>Rec: stopReceiving(lost)
    Rec->>Store: addAll, with a "lost" event
    Switch-->>Cubit: connectionLost
    Cubit->>Live: connectionFailed: "Strap disconnected", Try again
  end
```

### The same path on Android

- **Threads:** `LeConnection`'s GATT callbacks arrive on binder threads and
  post to the main looper, which sends to Dart. There's no actor; the main
  looper is the one place its state changes.
- **One operation at a time:** discovering services, writing the 0x2A37
  notification descriptor and reading the battery go through `GattQueue`,
  since Android silently drops a GATT operation started while another is
  in flight. Each has a 5-second timeout.
- **GATT error 133:** a connection that fails with it is retried once,
  after 600 ms, within the same 10-second connect timeout
  (`ConnectionChange` decides).
- **Notifications** need `setCharacteristicNotification` and a write to the
  characteristic's descriptor, where iOS needs one `setNotifyValue`.

### Saving, and trying again

`ReadingRecorder` keeps what isn't stored yet in an `UnsavedQueue`, and is
always in one of these states (`_SaveState`, a sealed class). Each holds
only what it needs, such as its own timer, so there's never more than one
save or one timer running.

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Saving: something arrives
  Saving --> Idle: all stored
  Saving --> CoolingDown: storing failed
  CoolingDown --> Saving: after 5 s, if asked to save or it's the first failure
  CoolingDown --> WaitingToRetry: after 5 s otherwise
  WaitingToRetry --> Saving: the wait ends, or asked to save
```

- **Saving** stores one batch after another until none are waiting, or one
  fails.
- **Asked to save** means `saveNow()`: the app leaves or comes back to the
  foreground, or the user taps Retry now on the storage banner. While
  cooling down, it's remembered until the 5 seconds are up.
- **Each failure in a row doubles the wait,** cooling down included, from
  5 seconds to at most a minute.
- **A store that throws** counts as a failure. That's a bug, so it's also
  reported.
- **What the app sees** (`statuses`) is worked out from the state and the
  queue: idle when everything is stored, saving while storing, and behind
  from the first failure until a batch is stored, even while trying again.
- **Closing** ends any state, and waits for a running save.

### Who decides what

| Step | Decided by | Why there |
| --- | --- | --- |
| Which source is current | `StrapSelection` (`DemoSelection` in debug and profile builds), through `SwitchableStrapDataSource` | The cubits never change source themselves, so switching straps or demo data is one place |
| Connected or why not | The native connection, as a typed `BleConnectResult` | Only the native side sees CoreBluetooth's and Android's states; Dart gets a closed set of outcomes it must handle |
| When to give up connecting | The native connection: 10 s | Explicit, rather than left to each OS's own timing |
| What the bytes mean | `parseHeartRateMeasurement`, in Dart, once | One parser for both platforms, tested with fixtures; native code passes bytes through untouched |
| Whether a bpm is plausible | `BeatsPerMinute.tryFrom`: 1 to 250 | A wrong number can't reach the screen or the watch |
| Whether a reading is current | `LiveHeartRateCubit`: 10 s after its timestamp | Judged from when it was measured, not whether the strap still counts as connected |
| What's stored, and when | `ReadingRecorder`, fed every sample by `SwitchableStrapDataSource` | Every sample from whichever source is current is stored, with when samples start, are lost or stop. Its in-memory queue keeps the live screen going while storing fails, and retries |
| How it's stored | `DriftReadingStore`, behind `ReadingStore` | Each batch is one transaction in the encrypted database, on a background isolate. Failures come back as typed results the recorder handles |

The risks these steps guard against are in the
[hazard table](hazards.md).
