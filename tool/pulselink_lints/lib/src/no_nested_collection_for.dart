// Copyright (c) 2026 Justin Peckner
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.

import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// Flags an `if` or `for` directly inside a `for` in a list, set or map
/// literal, such as `[for (final x in xs) if (x > 1) x]`.
///
/// It reads like nested statements missing their braces, but Dart has no
/// braces for these: `{x}` there is a set. For statements,
/// `curly_braces_in_flow_control_structures` requires them. A `for` or `if`
/// on its own in a literal is fine, as is an `if` with elements of its own.
class NoNestedCollectionFor extends AnalysisRule {
  new()
    : super(
        name: 'no_nested_collection_for',
        description: "Don't nest an `if` or `for` in a collection `for`.",
      );

  static const LintCode code = LintCode(
    'no_nested_collection_for',
    "Don't put an `if` or `for` directly inside a collection `for`: it "
        "can't have braces.",
    correctionMessage:
        'Filter with `where` or flatten with `expand`, or build the '
        "collection with `for` statements. If it's truly needed, add a "
        'comment saying why, then '
        "'// ignore: pulselink_lints/no_nested_collection_for'.",
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addForElement(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AnalysisRule rule;

  @override
  void visitForElement(ForElement node) {
    // CollectionElement's other subtypes include the analyzer's own
    // implementation classes, which can't be named outside the analyzer,
    // hence the catch-all.
    switch (node.body) {
      case IfElement(:final ifKeyword):
        rule.reportAtToken(ifKeyword);
      case ForElement(:final forKeyword):
        rule.reportAtToken(forKeyword);
      case _:
        break;
    }
  }
}
