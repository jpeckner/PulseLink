// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

// test_reflective_loader finds test cases by their `test_` prefix.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:pulselink_lints/src/avoid_sql_string_building.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(AvoidSqlStringBuildingTest);
  });
}

/// Stand-ins for drift's and sqlite3's SQL methods, so the tests need
/// neither package.
const _database = '''
class Database {
  void customStatement(String sql, [List<Object?> args = const []]) {}
  void execute(String sql, [List<Object?> parameters = const []]) {}
  void select(Object table) {}
}

''';

@reflectiveTest
class AvoidSqlStringBuildingTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = AvoidSqlStringBuilding();
    super.setUp();
  }

  /// Expects one lint, on [flagged], in [body], a function given `db` and
  /// `value`.
  Future<void> _expectLint(String body, String flagged) {
    final code =
        '${_database}void f(Database db, String value) {\n  $body\n}\n';
    return assertDiagnostics(code, [
      lint(code.lastIndexOf(flagged), flagged.length),
    ]);
  }

  Future<void> _expectNoLint(String body) => assertNoDiagnostics(
    '${_database}const table = "readings";\n'
    'void f(Database db, String value) {\n  $body\n}\n',
  );

  // Flagged.

  Future<void> test_interpolation() => _expectLint(
    r"db.customStatement('DELETE FROM t WHERE id = $value');",
    r"'DELETE FROM t WHERE id = $value'",
  );

  Future<void> test_concatenation() => _expectLint(
    "db.execute('DELETE FROM t WHERE id = ' + value);",
    "'DELETE FROM t WHERE id = ' + value",
  );

  Future<void> test_variable() => _expectLint('db.execute(value);', 'value');

  Future<void> test_adjacentWithInterpolation() => _expectLint(
    r"db.execute('DELETE FROM t ' 'WHERE id = $value');",
    r"'DELETE FROM t ' 'WHERE id = $value'",
  );

  // Not flagged.

  Future<void> test_literal() =>
      _expectNoLint("db.customStatement('PRAGMA foreign_keys = ON');");

  Future<void> test_literalWithVariables() =>
      _expectNoLint("db.execute('DELETE FROM t WHERE id = ?', [value]);");

  Future<void> test_adjacentLiterals() =>
      _expectNoLint("db.execute('DELETE FROM t ' 'WHERE id = ?', [value]);");

  Future<void> test_constVariable() => _expectNoLint('db.execute(table);');

  Future<void> test_notString() => _expectNoLint('db.select(value.length);');

  Future<void> test_otherMethod() => _expectNoLint('print(value);');
}
