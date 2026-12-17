// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulselink/data/drift/pulselink_database.dart';

import 'generated/schema.dart';

// The schemas in drift_schemas/ and generated/ come from
// `dart run drift_dev make-migrations`, run after every change to the
// tables, with schemaVersion one higher. With a second version, it adds a
// test here for each migration, from every saved version to the latest.

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('the current version is the latest saved one, and the tables match '
      'its schema', () async {
    final version = GeneratedHelper.versions.last;
    final schema = await verifier.schemaAt(version);
    final database = PulseLinkDatabase(schema.newConnection());
    addTearDown(database.close);

    // Fail if the tables changed without a new schema version, or the new
    // version's schema wasn't saved.
    expect(database.schemaVersion, version);
    await verifier.migrateAndValidate(database, version);
  });
}
