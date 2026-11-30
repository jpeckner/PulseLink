#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Checks the layout of each if and guard condition list.

Usage: check_swift_conditions.py <folder or .swift file> [...]

CLAUDE.md's "Swift formatting" rule: the first condition starts on the
`if` or `guard` line. When there are two or more comma-separated
conditions, each later one is on its own line, and the `{` (for `if`) or
`else` (for `guard`) starts the line after the last condition:

    guard let sink,
        let central
    else {
        return
    }

A single condition can share the line with its `{` or `else`, even if it
spans lines, and `&&` inside a condition doesn't count as a second one. This reports each
statement that breaks the rule, in SwiftLint's format, so Xcode shows it
inline. Exits 1 if it reports anything.

SwiftLint has no rule for condition lists, and its regex rules can't tell a
condition's comma from one inside a call such as `f(a, b)`, hence this
script. It reads Swift as tokens, skipping comments and string literals
(including raw and multi-line ones), and splits each condition list on
commas outside brackets. tool/lint_native.sh runs it with SwiftLint, on the
same folders, and tool/check_native_lints.sh proves it reports. Pigeon's
generated `*.pigeon.swift` files are skipped.
"""

import os
import sys

RULE = "one_condition_per_line"
OPENING = {"(": ")", "[": "]", "{": "}"}


def swift_files(paths):
    for path in paths:
        if os.path.isfile(path):
            yield path
            continue
        for folder, _, names in os.walk(path):
            for name in sorted(names):
                if name.endswith(".swift") and not name.endswith(".pigeon.swift"):
                    yield os.path.join(folder, name)


class Tokenizer:
    """Splits Swift source into (text, line, column) tokens: words, and
    single punctuation characters. Comments and string literals are skipped,
    except that the code inside string interpolations is tokenized, so its
    brackets stay balanced. Compiler directives (`#if` and the like) are
    skipped to the end of their line."""

    def __init__(self, source):
        self.source = source
        self.i = 0
        self.line = 1
        self.line_start = 0
        self.tokens = []

    def advance(self, count=1):
        for _ in range(count):
            if self.source[self.i] == "\n":
                self.line += 1
                self.line_start = self.i + 1
            self.i += 1

    def at(self, text):
        return self.source.startswith(text, self.i)

    def run(self):
        self.code(stop_at_close_paren=False)
        return self.tokens

    def code(self, stop_at_close_paren):
        """Reads code until the end, or, inside an interpolation, until its
        closing parenthesis (which it consumes)."""
        depth = 0
        source = self.source
        while self.i < len(source):
            ch = source[self.i]
            if ch == "\n" or ch.isspace():
                self.advance()
            elif self.at("//"):
                while self.i < len(source) and source[self.i] != "\n":
                    self.advance()
            elif self.at("/*"):
                self.block_comment()
            elif ch == "#" and self.directive_starts_here():
                while self.i < len(source) and source[self.i] != "\n":
                    self.advance()
            elif ch == '"' or (ch == "#" and self.raw_string_starts_here()):
                self.string()
            elif ch.isalnum() or ch == "_":
                start, line, column = self.i, self.line, self.i - self.line_start + 1
                while self.i < len(source) and (source[self.i].isalnum() or source[self.i] == "_"):
                    self.advance()
                self.tokens.append((source[start:self.i], line, column))
            else:
                if stop_at_close_paren:
                    if ch == "(":
                        depth += 1
                    elif ch == ")":
                        if depth == 0:
                            self.advance()
                            return
                        depth -= 1
                self.tokens.append((ch, self.line, self.i - self.line_start + 1))
                self.advance()

    def block_comment(self):
        # Swift's block comments nest.
        nesting = 0
        while self.i < len(self.source):
            if self.at("/*"):
                nesting += 1
                self.advance(2)
            elif self.at("*/"):
                nesting -= 1
                self.advance(2)
                if nesting == 0:
                    return
            else:
                self.advance()

    def directive_starts_here(self):
        before = self.source[self.line_start:self.i]
        word = self.source[self.i + 1:self.i + 8]
        return before.strip() == "" and word.split(" ")[0].rstrip() in (
            "if", "elseif", "else", "endif", "warning", "error", "sourceLocation",
        )

    def raw_string_starts_here(self):
        j = self.i
        while j < len(self.source) and self.source[j] == "#":
            j += 1
        return j < len(self.source) and self.source[j] == '"'

    def string(self):
        hashes = 0
        while self.source[self.i] == "#":
            hashes += 1
            self.advance()
        multiline = self.at('"""')
        quote = '"""' if multiline else '"'
        self.advance(len(quote))
        closing = quote + "#" * hashes
        interpolation = "\\" + "#" * hashes + "("
        while self.i < len(self.source):
            if self.at(closing):
                self.advance(len(closing))
                return
            if self.at(interpolation):
                self.advance(len(interpolation))
                self.code(stop_at_close_paren=True)
            elif hashes == 0 and self.source[self.i] == "\\":
                self.advance(2)
            else:
                self.advance()


def findings(path):
    with open(path, encoding="utf-8") as f:
        tokens = Tokenizer(f.read()).run()
    for index, (text, line, column) in enumerate(tokens):
        if text not in ("if", "guard"):
            continue
        terminator = "{" if text == "if" else "else"
        # Each condition as [first line, last line], split on commas outside
        # brackets, up to the `{` or `else` outside brackets.
        conditions = []
        stack = []
        end_line = None
        for word, word_line, _ in tokens[index + 1:]:
            if not stack and word == terminator:
                end_line = word_line
                break
            if word in OPENING:
                stack.append(OPENING[word])
            elif stack and word == stack[-1]:
                stack.pop()
            if not stack and word == ",":
                conditions.append(None)
                continue
            if not conditions or conditions[-1] is None:
                if conditions:
                    conditions.pop()
                conditions.append([word_line, word_line])
            else:
                conditions[-1][1] = word_line
        if end_line is None or not conditions:
            continue
        statement = "an `if`" if text == "if" else "a `guard`"
        if conditions[0][0] != line:
            yield (
                f"{path}:{line}:{column}: error: The first condition of {statement} "
                f"starts on the `{text}` line ({RULE})"
            )
        elif len(conditions) > 1 and not (
            end_line > conditions[-1][1]
            and all(current[0] > previous[1] for previous, current in zip(conditions, conditions[1:]))
        ):
            yield (
                f"{path}:{line}:{column}: error: {statement.capitalize()} with two or more conditions "
                f"puts each on its own line, with `{terminator}` starting the line after "
                f"the last ({RULE})"
            )


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    reported = [line for path in swift_files(sys.argv[1:]) for line in findings(path)]
    for line in reported:
        print(line)
    return 1 if reported else 0


if __name__ == "__main__":
    sys.exit(main())
