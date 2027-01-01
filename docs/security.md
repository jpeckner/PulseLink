# PulseLink security

How PulseLink protects the heart-rate readings it keeps, and what checks
that it does. Readings are health data, and they never leave the phone
except to the user's own Apple Watch. The aim is that someone who gets the
phone's files, a backup of it, the app's logs or another app on the same
phone learns nothing from them.

Keeping readings only on the phone is a choice for PulseLink as it is
now, not a rule for every health app. A consumer health app would
usually back them up to the cloud and download them again, onto a new
phone or once there's room; section 11 says what that would take.

Each practice names the code that does it and the check that proves it,
so this can be verified rather than trusted. Section 10 lists what isn't
covered.

## 1. The database is encrypted

Every reading is stored in one SQLite database, and the whole file is
encrypted, along with SQLite's journal files beside it.

- **The cipher.** `package:sqlite3` bundles
  [SQLite3MultipleCiphers](https://utelle.github.io/SQLite3MultipleCiphers/)
  in place of plain SQLite: `hooks: user_defines: sqlite3: source: sqlite3mc`
  in `pubspec.yaml`. Its default cipher, ChaCha20-Poly1305, encrypts each
  page and authenticates it, so a page that was changed on disk fails to
  read instead of giving the app altered data. Its license is MIT, and it
  needs no OpenSSL.
- **No plaintext temporary files.** `package:sqlite3`'s builds keep
  temporary tables and indexes in memory (`SQLITE_TEMP_STORE=2`), so sorting
  a large query never writes readings to a temporary file unencrypted.
- **Checked every time it opens.** `EncryptedDatabase`'s unlock step
  (`lib/data/drift/encrypted_database.dart`) runs first on every connection,
  on drift's background isolate. It sets the key with `PRAGMA hexkey`, then
  calls `sqlite3mc_version()`, which plain SQLite doesn't have. Dart can
  fall back to the system's SQLite if the bundled one fails to load, and
  this check turns that into a failure to open rather than a database
  written unencrypted. It then reads the schema, so a wrong key fails at
  once, as "file is not a database", rather than halfway through a query.
- **A failure to open is a typed result.** `DriftReadingStore` turns it
  into `ReadingStoreResult.failed`, reported through `TrackerService`.
  `ReadingRecorder` keeps the readings in memory meanwhile, and tries
  again; from `feat/Milestone9_SaveWarning` on, a banner says they aren't
  being saved. The queue is never written to a file: that would put
  readings outside the encrypted database.
- **On top of the platform's own encryption.** iOS Data Protection encrypts
  app files with a key tied to the passcode, using the default class,
  `NSFileProtectionCompleteUntilFirstUserAuthentication`, which keeps files
  readable while the phone is locked after its first unlock since it
  started. Android encrypts app storage the same way (file-based encryption,
  credential-encrypted storage). PulseLink doesn't use iOS's stricter
  `NSFileProtectionComplete`: recording while the phone is locked
  (Milestone 7) needs to write then. The database's own encryption is what
  protects it in a backup or a copied file, where the platform's doesn't
  apply.

Tests: `test/data/drift/encrypted_database_test.dart` stores a reading,
then checks the file doesn't start with SQLite's header and that plain
SQLite can't read it; that it reopens with the stored key; that a wrong key
fails; and that opening tries again once the key can be read. These tests
run against the real SQLite3MultipleCiphers build.

## 2. The key lives in secure storage

- **One random 256-bit key per install,** from `Random.secure()`,
  generated the first time the database opens (`DatabaseKey.generate` in
  `lib/data/drift/database_key.dart`). It's never written to a file, never
  put in the database and never logged: `DatabaseKey.toString()` and
  `SecretFound.toString()` print `redacted` instead of the value.
- **Kept only in the platform's secure storage,** through `SecretStore`
  (`lib/data/secret_store.dart`). Its one implementation,
  `PlatformSecretStore` (`lib/data/secret_store/platform_secret_store.dart`),
  uses `flutter_secure_storage`:
  - **iOS:** the Keychain, with
    `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`
    (`KeychainAccessibility.first_unlock_this_device`) and not
    synchronizable. "This device only" means the key never goes to iCloud
    Keychain or into a backup that can be restored onto another phone.
    "After first unlock" lets background recording read it while the phone
    is locked.
  - **Android:** values encrypted with AES-GCM, under a key wrapped by an
    RSA key held in the Android Keystore, which is hardware-backed on
    phones that have the hardware. `resetOnError: false`: the package
    otherwise wipes everything it stores when it can't decrypt, which would
    lose the key, and with it every reading.
- **Each build has its own key.** The debug, profile and release builds
  have different bundle IDs, so their own Keychain items, preferences and
  databases.

`DatabaseKeys.obtain()` decides what to do at open:

| What it finds | What it does | Why |
| --- | --- | --- |
| A valid key | Uses it. | The usual case. |
| No key, and no database | Makes a key and stores it. | The first launch. |
| No key, but a database file | Deletes the database and SQLite's files beside it, notes it, then makes and stores a new key. | Without its key the file can never be read: a phone restored from a backup has the file but not the key. The file is deleted before the new key is stored, so a failure between the two can't leave a key that doesn't fit the file. |
| A malformed key | Reports it, without the value, then starts again as above. | Only this app writes it, so this shouldn't happen. |
| The store can't be read | Fails to open, deletes nothing, and tries again on the next query. | An iPhone not yet unlocked since it started can't read the Keychain. The key may well be there. |
| The new key can't be stored | Fails to open, and tries again on the next query. | Nothing is stored that couldn't be read back. |

`EncryptedDatabase` makes "tries again" work. drift's own `LazyDatabase`
keeps a failed open forever. This one clears it, so the next query, or Try
again on the error screen, opens the database once the key can be read.

Tests: `test/data/drift/database_key_test.dart` covers every row of the
table, including that an unreadable store never deletes the database.
`test/data/secret_store/platform_secret_store_test.dart` checks the
Keychain and Keystore options and that platform failures are reported
without the value.

## 3. The file system is locked down

- **Inside the app's sandbox, out of sight.** The database is at
  `database/pulselink.sqlite` in the app's Application Support folder
  (`pulseLinkDatabasePath`), not in Documents. Other apps can't read either
  folder, and the Files app never shows Application Support. Nothing is
  written to shared or external storage.
- **Out of backups and transfers.** The key never leaves the phone, so a
  copy of the database in a backup is ciphertext nobody could read. Leaving
  it out keeps it out of the user's iCloud, Google Drive and computer
  backups altogether.
  - **iOS:** `DatabaseFolder.prepare` (`ios/Runner/Components/DatabaseFolder.swift`)
    creates the `database` folder and sets `isExcludedFromBackup` on it,
    which covers everything inside. `AppDelegate` runs it before registering
    any plugin, so before the Dart side can ask `path_provider` where the
    database goes. Tests: `ios/RunnerTests/DatabaseFolderTests.swift`.
  - **Android:** `android:allowBackup="false"` and
    `android:dataExtractionRules`
    (`android/app/src/main/res/xml/data_extraction_rules.xml`), which leave
    every domain (files, databases, shared preferences, external) out of
    both cloud backups and device-to-device transfer. The app's minimum is
    Android 12, where these rules apply.
- **The cost:** readings don't move to a new phone. History export, if it
  comes, would be one way to keep them, as a file the user chooses to share;
  a cloud backup the app runs itself would be another (section 11).

## 4. SQL can't be injected

- **drift's typed queries bind every value.** Inserts, selects and deletes
  built from the generated tables never put a value into the SQL text.
- **Raw SQL is constant text, with values in bound variables,** such as
  `_deleteOldest`'s `LIMIT ?` with `Variable.withInt`. SQLite never reads a
  bound value as SQL.
- **A lint enforces it.** `avoid_sql_string_building`
  (`tool/pulselink_lints`) flags SQL passed to drift's `customStatement`,
  `customSelect`, `customUpdate`, `customInsert` and
  `customWriteReturning`, or to `package:sqlite3`'s `execute`, `select` and
  `prepare`, unless it's a string literal without interpolation or a
  `const`. It runs on tests too. `tool/check_lint_plugin.sh` proves it
  reports.
- **The one exception is the key.** A pragma takes no bound variables, so
  `EncryptedDatabase`'s unlock step puts the key into
  `PRAGMA hexkey = '...'`. It's always exactly 64 lowercase hex digits,
  which `DatabaseKey.tryParse` checks before a stored key is used, so it
  can't contain a quote or anything else that would change the statement.
  The line ignores the lint with a comment saying so.
- **Rows read back are untrusted input.** `DriftReadingStore` checks each
  stored row like a packet from a strap: one that isn't a valid reading is
  left out and reported, never shown.

## 5. Logs carry no health data

Everything the app logs goes through one tracker per platform:
`TrackerService` in Dart, `ErrorTracker` in Swift and Kotlin (see "Error
handling" in `CLAUDE.md`). A crash reporting service would plug in there,
so nothing that reaches a tracker may be health data.

- **No readings in log messages.** Messages say what happened ("Deleted the
  oldest 3600 readings to make room"), never a heart rate, RR interval or
  skin-contact value.
- **State changes are logged by type only.** `AppBlocObserver` notes "from
  `LiveHeartRateWaiting` to `LiveHeartRateReading`", not the states
  themselves, which hold the heart rate.
  `test/app/app_bloc_observer_test.dart` checks a value never appears.
- **Secrets print as `redacted`:** `DatabaseKey`, `SecretFound`.
  `PlatformSecretStore` reports which action failed, never the value.
- **Logs stay on the phone.** `dart:developer` (shown only to an attached
  debugger), Apple's unified log and Logcat. No crash reporting service is
  connected yet.
- **A place to redact.** `redactedValue` in `TrackerService` and
  `ErrorTracker` is where personal information would be stripped before a
  report leaves the phone. It removes nothing yet, since nothing leaves.

## 6. Outside input is checked, never trusted

- **Strap packets.** `HeartRateMeasurementParser`
  (`lib/domain/heart_rate_measurement_parser.dart`) is the only code that
  reads Heart Rate Measurement bytes. A malformed packet is dropped and
  noted, never turned into a number, and a bpm outside 1-250 isn't treated
  as a reading (`BeatsPerMinute`).
- **Platform-channel and watch messages** come back as typed results or
  `null`, never a crash (see "No assertions" in `CLAUDE.md`). The watch
  ignores a message it can't read.
- **Stored data:** rows from the database (section 4) and the key from
  secure storage (section 2) are both checked before use.

## 7. Nothing goes over the network

- **No network access in release builds.** The release Android build has
  no `INTERNET` permission; only the debug and profile manifests add it,
  for Flutter's tooling. The app has no networking code on either
  platform, no analytics and no ads.
- **The only data that leaves the phone** is the current heart-rate
  snapshot (the latest reading, the strap's status and whether readings
  are being saved), sent to the user's own paired Apple Watch through
  WatchConnectivity, which Apple encrypts. The watch app writes nothing to
  disk itself; WatchConnectivity keeps the latest snapshot as the
  application context, in the watch's own protected storage.
- **Least privilege.** On Android, Bluetooth scanning is declared
  `neverForLocation`, so the app needs no location permission. The only
  exported component is the launcher activity. On iOS, the one permission
  is Bluetooth.

## 8. Release builds and dependencies

- **No debug code ships.** Demo data and the debug override live only in
  `debug_*.dart` files and `debug/` folders, which only `debugApp` reaches.
  The pre-merge checks build both release apps and search the binaries for
  them (`check_release_binary.py`), and for SwiftUI previews
  (`check_release_previews.py`).
- **Pinned, verified dependencies.** `pubspec.lock` is committed. The
  SQLite3MultipleCiphers binaries `package:sqlite3` downloads at build time
  come from its GitHub releases, built in GitHub Actions, and are checked
  against SHA-256 hashes published with the package. They carry SLSA build
  attestations, which `gh attestation verify --repo simolus3/sqlite3.dart
  <file>` checks; the files are under
  `.dart_tool/hooks_runner/shared/sqlite3/`.
- **A privacy manifest.** `ios/Runner/PrivacyInfo.xcprivacy` tells Apple
  that the app collects no data and tracks no one, and why it uses two APIs
  Apple asks about: the free space, for the nearly full warning, and file
  metadata, which the database library reads. Code that starts using
  another of Apple's "required reason" APIs adds it there.
- **No secrets in the repository.** The app needs no API keys. The
  pre-merge checks look for keys, tokens and signing files in every
  branch's diff.

## 9. What checks it

| Practice | Checked by |
| --- | --- |
| The database file is encrypted, and plain SQLite can't read it | `test/data/drift/encrypted_database_test.dart` |
| The encrypting SQLite is the one loaded | `EncryptedDatabase`'s unlock step, at every open |
| The key's lifecycle, including never deleting on an unreadable store | `test/data/drift/database_key_test.dart` |
| Keychain and Keystore options | `test/data/secret_store/platform_secret_store_test.dart` |
| iOS backup exclusion | `ios/RunnerTests/DatabaseFolderTests.swift` |
| Android backup and transfer rules | `AndroidManifest.xml` and `data_extraction_rules.xml`, by review |
| SQL never built from strings | `avoid_sql_string_building` lint, proven by `tool/check_lint_plugin.sh` |
| No health data in state-change logs | `test/app/app_bloc_observer_test.dart` |
| No health data in other log messages | Review: no lint can tell what a value means |
| No debug code in release builds | Pre-merge release-binary check |
| No secrets in the repository | Pre-merge secrets scan |

## 10. What isn't covered

- **A phone that's unlocked, or broken into while the app runs.** The key
  is in the app's memory while the database is open. Someone who can
  inspect a jailbroken or rooted phone's memory, or who has the phone
  unlocked in hand, can see what the app can.
- **Readings don't survive a new phone,** by design (section 3), and
  readings deleted to make room on a full phone are gone for good. Cloud
  backup would change both (section 11).
- **The iOS Keychain item outlives the app.** iOS keeps Keychain items
  after an app is deleted. A reinstall finds the old key with no database,
  and makes a new database with it; the key alone reveals nothing.
- **Redaction removes nothing yet** (section 5). Before a crash reporting
  service is connected, `redactedValue` needs to do its job, and the log
  messages need a review.
- **The app switcher.** iOS and Android show a snapshot of the last screen
  in the app switcher, which can include the last heart rate. Hiding it is
  a possible later change.
- **Code obfuscation isn't used.** Dart is compiled ahead of time, and the
  binary holds no secrets to hide, so `--obfuscate` would add little but
  harder-to-read crash reports.

## 11. If readings leave the phone later

PulseLink doesn't move readings off the phone, apart from the snapshot sent
to the watch (section 7). A consumer health app usually would: it would
upload them to the cloud, and download them back to the phone when the user
gets a new phone, reinstalls the app, or frees up space after older readings
were deleted to make room. That's a reasonable feature, not a mistake to
avoid, but it changes most of this document, so it would be designed as a
change of its own rather than added in passing:

- **The user chooses it.** Uploading is off until the user turns it on,
  and they can see what's stored, download it, turn it off, and delete it
  from the cloud along with their account.
- **Encrypted all the way.** TLS in transit, and readings encrypted before
  they leave the phone, ideally under a key the user holds (such as a
  passkey or a recovery key) so the service can't read them. The phone's
  own database key (section 2) still never leaves the phone.
- **Downloads are untrusted input.** Readings coming back are checked like
  any other outside data (section 6), merged without duplicates, and stored
  under this phone's own key.
- **The rules here change with it.** Section 7 and the network permission,
  section 3's backup exclusion and its cost, the logging rules for a service
  that now sees requests, and the Security rules in `CLAUDE.md` and the build
  plan would all be updated in the same change.
- **The law changes too.** Health data held on a server brings in laws a
  phone-only app mostly avoids, such as the GDPR's rules for health data in
  the EU, US state health privacy laws, and the FTC's Health Breach
  Notification Rule. HIPAA usually doesn't apply to a consumer app the user
  picks for themselves, unless it works for a healthcare provider or
  insurer.
