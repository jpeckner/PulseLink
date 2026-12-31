// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

/// Flags SQL text that isn't a constant, passed to a method that runs SQL:
/// drift's `customStatement`, `customSelect`, `customUpdate`,
/// `customInsert` and `customWriteReturning`, and package:sqlite3's
/// `execute`, `select` and `prepare`.
///
/// SQL built from strings, by interpolation, `+` or a variable, can let a
/// value change the statement itself: SQL injection. Values go in bound
/// variables instead (drift's `Variable`, sqlite3's parameter list), which
/// SQLite never reads as SQL. A string literal without interpolation, or a
/// `const` variable holding one, is fine.
///
/// Only calls whose SQL argument is a `String` are checked, so drift's
/// `select(table)` isn't.
class AvoidSqlStringBuilding extends AnalysisRule {
  new()
    : super(
        name: 'avoid_sql_string_building',
        description: 'Pass SQL as a constant, with values in variables.',
      );

  static const LintCode code = LintCode(
    'avoid_sql_string_building',
    "Don't build SQL from strings: a value could change the statement.",
    correctionMessage:
        'Write the SQL as a string literal or const, with `?` for each value, '
        "and pass the values as bound variables (drift's `Variable`, "
        "sqlite3's parameter list). If it's truly needed, add a comment "
        "saying why it's safe, then "
        "'// ignore: pulselink_lints/avoid_sql_string_building'.",
  );

  /// Methods whose first argument is SQL text.
  static const _sqlMethods = {
    'customStatement',
    'customSelect',
    'customUpdate',
    'customInsert',
    'customWriteReturning',
    'execute',
    'select',
    'prepare',
  };

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodInvocation(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!AvoidSqlStringBuilding._sqlMethods.contains(node.methodName.name)) {
      return;
    }
    // The SQL is the first argument, positional. Argument's other subtypes
    // include the analyzer's own ArgumentImpl, which can't be named outside
    // the analyzer, hence the catch-all.
    final sql = switch (node.argumentList.arguments.firstOrNull) {
      final Expression expression => expression,
      _ => null,
    };
    if (sql == null || !(sql.staticType?.isDartCoreString ?? false)) {
      return;
    }
    if (!_isConstant(sql)) {
      rule.reportAtNode(sql);
    }
  }

  /// Whether [sql] is fixed text: a literal without interpolation, or a
  /// `const` variable.
  static bool _isConstant(Expression sql) => switch (sql) {
    SimpleStringLiteral() => true,
    AdjacentStrings(:final strings) => strings.every(_isConstant),
    ParenthesizedExpression(:final expression) => _isConstant(expression),
    Identifier(:final element) => _isConstVariable(element),
    PropertyAccess(:final propertyName) => _isConstVariable(
      propertyName.element,
    ),
    // Anything else, interpolation and `+` included, could hold a value.
    _ => false,
  };

  static bool _isConstVariable(Element? element) => switch (element) {
    PropertyAccessorElement(:final variable) => variable.isConst,
    VariableElement(:final isConst) => isConst,
    _ => false,
  };
}
