# data

Everything that talks to the outside world, behind interfaces so it can be
faked in tests: `StrapDataSource` (BLE or fake), `StrapScanner` (BLE),
`AppSettings` (opens the app's page in Settings), `ReadingStore` (every
reading, in SQLite through drift), and `WatchBridge` (WatchConnectivity via
platform channels).
`SwitchableStrapDataSource` owns the current source, and is where readings
enter the store: it hands every sample to `ReadingRecorder`, which stores it,
and when samples start, are lost or stop, through `ReadingStore`. What can't
be stored yet waits in memory, in the recorder's `UnsavedQueue`, and is
tried again.
`ReadingRetention` deletes readings once they're 30 days old, as new ones are
stored. `SecretStore` (the Keychain or Android Keystore) holds the database's
key; `secret_store/` has its implementation.
`TrackerService` is where errors are reported from, and normal events
noted, for now through `dart:developer`; a crash reporting service would
plug in there.

`ble/` holds the BLE implementations. They talk to native code (CoreBluetooth
on iOS, Android's BLE APIs on Android) through Pigeon platform channels: the
contract is `pigeons/ble_api.dart`, and `tool/pigeon.sh` generates
`ble_api.pigeon.dart` and its Swift and Kotlin counterparts from it. Only this
folder imports the generated code; everything above it sees domain types.
The `keep_pigeon_imports_local` lint enforces that, since Pigeon can't make
the generated fields private.

`app_settings/` and `device_storage/` work the same way, with their own
contracts, `pigeons/app_settings_api.dart` and
`pigeons/device_storage_api.dart`. Pigeon allows one Swift or Kotlin error
class per module, so those contracts leave it to `ble_api.dart`'s generated
code.

`app_version/` reads the installed app's version and build number through
the `package_info_plus` plugin, rather than a Pigeon contract of its own:
it's one read at launch, which needs no native code of PulseLink's.
`main()` reads it once and passes the value down, so nothing above needs
an interface to fake.

`drift/` holds PulseLink's SQLite database, `PulseLinkDatabase`, whose
tables drift generates code for, and `DriftReadingStore`. The database is
encrypted: `EncryptedDatabase` opens it with the key `DatabaseKeys` finds or
makes, in the app's backup-excluded Application Support folder (see
[docs/security.md](../../docs/security.md)). Times are stored
as microseconds since the epoch, and enums by name, so changing an enum
never changes what a stored row means. A row read back is checked like any
outside input: one that isn't a valid reading is left out and reported.
Rows don't say where they came from: debug and profile builds mark demo
data in the `demo_readings` and `demo_connection_events` tables, through
the `RowMarker` the store takes. Only `DebugDemoMarker` (in `drift/debug/`,
which `debugApp` passes) implements it. It creates those tables itself,
with the first demo row, so they aren't part of `PulseLinkDatabase` or its
saved schemas, and a release build's database never has them.
For long ranges, `heartRateByMinute` works out each minute's lowest, average
and highest heart rate in SQL, rather than loading every reading.
After any change to the tables, raise `schemaVersion`, write the migration,
and run `dart run drift_dev make-migrations`, which saves the new schema in
`drift_schemas/` and writes the migration tests in `test/drift/`.

`watch/` holds `PigeonWatchBridge`, which sends heart-rate snapshots to the
Apple Watch app through the iPhone's WatchConnectivity code
(`ios/Runner/Watch/`). Its contract is `pigeons/watch_api.dart`, which has no
Android side: there's no watch app on Android. Only this folder imports
`watch_api.pigeon.dart`.
