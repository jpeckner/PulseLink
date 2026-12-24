// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

// test_reflective_loader finds test cases by their `test_` prefix.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:pulselink_lints/src/no_nested_collection_for.dart';
import 'package:test/test.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(NoNestedCollectionForTest);
  });
}

@reflectiveTest
class NoNestedCollectionForTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = NoNestedCollectionFor();
    super.setUp();
  }

  /// Expects a lint on each `if` or `for` in [code] that follows a `)`.
  Future<void> _expectLints(String code) {
    final nested = RegExp(r'(?<=\)\s+)(if|for)\b').allMatches(code);
    expect(nested, isNotEmpty);
    return assertDiagnostics(code, [
      for (final match in nested) lint(match.start, match.end - match.start),
    ]);
  }

  // Flagged.

  Future<void> test_ifInFor() => _expectLints('''
List<int> f(List<int> xs) => [
  for (final x in xs)
    if (x > 1) x,
];
''');

  Future<void> test_ifElseInFor() => _expectLints('''
List<int> f(List<int> xs) => [
  for (final x in xs)
    if (x > 1) x else 0,
];
''');

  Future<void> test_ifCaseInFor() => _expectLints('''
List<int> f(List<int?> xs) => [
  for (final x in xs)
    if (x case final y?) y,
];
''');

  Future<void> test_forInFor() => _expectLints('''
List<int> f(List<List<int>> xs) => [
  for (final x in xs)
    for (final y in x) y,
];
''');

  Future<void> test_ifInForInFor() => _expectLints('''
List<int> f(List<List<int>> xs) => [
  for (final x in xs)
    for (final y in x)
      if (y > 1) y,
];
''');

  Future<void> test_ifInCStyleFor() => _expectLints('''
List<int> f() => [
  for (var i = 0; i < 3; i++)
    if (i > 1) i,
];
''');

  Future<void> test_set() => _expectLints('''
Set<int> f(List<int> xs) => {
  for (final x in xs)
    if (x > 1) x,
};
''');

  Future<void> test_map() => _expectLints('''
Map<int, int> f(List<int> xs) => {
  for (final x in xs)
    if (x > 1) x: x,
};
''');

  // Not flagged.

  Future<void> test_forAlone() => assertNoDiagnostics('''
List<int> f(List<int> xs) => [for (final x in xs) x + 1];
''');

  Future<void> test_ifAlone() => assertNoDiagnostics('''
List<int> f(int x) => [if (x > 1) x, if (x > 2) ...[x, x]];
''');

  Future<void> test_ifInsideInnerList() => assertNoDiagnostics('''
List<List<int>> f(List<int> xs) => [
  for (final x in xs) [if (x > 1) x],
];
''');

  Future<void> test_where() => assertNoDiagnostics('''
List<int> f(List<int> xs) => [
  ...xs.where((x) {
    return x > 1;
  }),
];
''');

  Future<void> test_statements() => assertNoDiagnostics('''
void f(List<int> xs) {
  for (final x in xs) {
    if (x > 1) {
      print(x);
    }
  }
}
''');
}
