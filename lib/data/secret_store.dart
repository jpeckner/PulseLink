// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

/// Where the app keeps secrets, such as the database key: the iOS Keychain
/// or, on Android, storage encrypted with a key in the Android Keystore.
/// Never in a file or the database. See docs/security.md.
abstract interface class SecretStore {
  /// The secret called [name], if there is one.
  Future<SecretRead> read(SecretName name);

  /// Stores [value] as the secret called [name], replacing any before it.
  Future<SecretWrite> write(SecretName name, String value);
}

/// Every secret the app keeps, so a misspelled or stray name can't compile.
enum SecretName {
  /// The key that encrypts the readings database.
  databaseKey('pulselink.database_key');

  new(this.storageKey);

  /// The name it's stored under. Fixed, rather than the case's name, so
  /// renaming a case never loses a secret already stored.
  final String storageKey;
}

/// What reading a secret found.
sealed class SecretRead {
  const new();
}

/// The secret, as stored.
final class SecretFound extends SecretRead {
  const new(this.value);

  final String value;

  // Never the value itself, so a secret can't reach a log.
  @override
  String toString() => 'SecretFound(redacted)';
}

/// There's no secret by that name: the store said so, rather than failing.
final class SecretMissing extends SecretRead {
  const new();
}

/// The store couldn't be read, such as an iPhone not yet unlocked since it
/// started. There may be a secret; it can't be known now. The store has
/// already reported it.
final class SecretUnreadable extends SecretRead {
  const new();
}

/// How storing a secret went.
enum SecretWrite {
  /// It's stored.
  done,

  /// It isn't stored. The store has already reported why.
  failed,
}
