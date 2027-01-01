// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:pulselink/data/secret_store.dart';

/// A [SecretStore] in memory, which can be made unreadable or fail writes.
class FakeSecretStore implements SecretStore {
  final secrets = <SecretName, String>{};

  /// While true, reads come back unreadable.
  bool unreadable = false;

  /// While true, writes fail and store nothing.
  bool failWrites = false;

  int writes = 0;

  @override
  Future<SecretRead> read(SecretName name) async {
    if (unreadable) {
      return const SecretUnreadable();
    }
    return switch (secrets[name]) {
      final value? => SecretFound(value),
      null => const SecretMissing(),
    };
  }

  @override
  Future<SecretWrite> write(SecretName name, String value) async {
    writes++;
    if (failWrites) {
      return SecretWrite.failed;
    }
    secrets[name] = value;
    return SecretWrite.done;
  }
}
